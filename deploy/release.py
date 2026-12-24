"""Выпуск новой версии игры.

Перед запуском подними config/version в project.godot и сохрани всё в git:
собирается именно то, что сохранено в git.

    python deploy/release.py            собрать и выложить обновление для игроков
    python deploy/release.py --server   ещё и обновить игровой сервер (игроков выкинет)
    python deploy/release.py --local D  только собрать и положить файлы в папку D
"""
import argparse, base64, gzip, hashlib, io, json, os, pathlib, re, shutil, subprocess, sys, tarfile, tempfile, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SSH_DIR = pathlib.Path.home() / ".ssh"
SIGN_KEY = SSH_DIR / "aizen_update_private.pem"
HOST = "ubuntu@56.228.131.45"
SSH_OPTIONS = ["-i", str(SSH_DIR / "id_ed25519_friends_srv"), "-o", "BatchMode=yes", "-o", "ConnectTimeout=10"]
WEB_DIR = "/var/www/aizen"


def run(*command, **options):
    return subprocess.run([str(part) for part in command], check=True, **options)


def ssh(script):
    run("ssh", *SSH_OPTIONS, HOST, "set -e\n" + script)


def godot(project, *arguments):
    result = run(shutil.which("godot_console"), "--headless", "--path", project, *arguments,
                 capture_output=True, text=True, encoding="utf-8", errors="replace")
    if "SCRIPT ERROR" in result.stdout + result.stderr:
        sys.exit("Ошибка в скриптах:\n" + result.stdout + result.stderr)


def sign(text):
    openssl = shutil.which("openssl") or r"C:\Program Files\Git\usr\bin\openssl.exe"
    result = run(openssl, "dgst", "-sha256", "-sign", SIGN_KEY, input=text.encode(), capture_output=True)
    return base64.b64encode(result.stdout).decode()


def main():
    parser = argparse.ArgumentParser(description="Выпуск новой версии AIzen")
    parser.add_argument("--server", action="store_true", help="обновить и игровой сервер")
    parser.add_argument("--local", metavar="D", help="ничего не выкладывать, положить файлы в папку D")
    options = parser.parse_args()

    if run("git", "-C", ROOT, "status", "--porcelain", capture_output=True, text=True).stdout.strip():
        sys.exit("Есть изменения, не сохранённые в git. Сначала сохрани их.")

    with tempfile.TemporaryDirectory(prefix="aizen-") as folder:
        work = pathlib.Path(folder)
        project = work / "project"
        archive = run("git", "-C", ROOT, "archive", "HEAD", capture_output=True).stdout
        tarfile.open(fileobj=io.BytesIO(archive)).extractall(project, filter="data")
        version = re.search(r'config/version="([\d.]+)"', (project / "project.godot").read_text("utf-8"))[1]
        print("Собираю версию", version, flush=True)
        godot(project, "--import")

        out = work / "out"
        out.mkdir()
        exe = work / "AIzen.exe"
        godot(project, "--export-release", "Windows", exe)
        # Битую сборку выкладывать нельзя: у игроков она встанет вместо рабочей.
        check = subprocess.run([str(exe), "--headless", "--quit-after", "60", "--", "--updated"],
                               capture_output=True, timeout=90)
        if check.returncode != 0 or b"SCRIPT ERROR" in check.stdout + check.stderr:
            sys.exit("Собранная игра не запускается, ничего не выложено.")
        game = exe.read_bytes()
        packed = gzip.compress(game, 6)
        name = f"AIzen-{version}.gz"
        (out / name).write_bytes(packed)
        info = json.dumps({"version": version, "file": name, "size": len(packed),
                           "sha256": hashlib.sha256(packed).hexdigest(), "game_size": len(game)})
        (out / "latest.json").write_text(json.dumps({"info": info, "signature": sign(info)}), "utf-8")
        # Архив для нового игрока: его скачивают один раз.
        with zipfile.ZipFile(out / "AIzen.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            z.write(exe, "AIzen/AIzen.exe")
            z.write(project / "CREDITS.md", "AIzen/CREDITS.md")

        if options.local:
            shutil.copytree(out, options.local, dirs_exist_ok=True)
            print("Готово:", options.local)
            return

        print("Выкладываю", flush=True)
        ssh(f"mkdir -p {WEB_DIR}/new")
        run("scp", "-q", *SSH_OPTIONS, *sorted(out.iterdir()), f"{HOST}:{WEB_DIR}/new/")
        # latest.json — последним: пока он старый, игроки не видят новую версию.
        ssh(f"cd {WEB_DIR}; mv new/{name} new/AIzen.zip .; mv new/latest.json .; rmdir new\n"
            f"ls -t AIzen-*.gz | tail -n +4 | xargs -r rm --")

        if options.server:
            server = work / "aizen-server.x86_64"
            godot(project, "--export-release", "Linux Server", server)
            (work / "server.gz").write_bytes(gzip.compress(server.read_bytes(), 6))
            run("scp", "-q", *SSH_OPTIONS, work / "server.gz", f"{HOST}:/tmp/aizen-server.gz")
            ssh("gunzip -c /tmp/aizen-server.gz | sudo tee /opt/aizen/new >/dev/null; rm /tmp/aizen-server.gz\n"
                "sudo chmod 755 /opt/aizen/new; sudo mv /opt/aizen/new /opt/aizen/aizen-server.x86_64\n"
                "sudo systemctl restart aizen-server; sleep 3; systemctl is-active aizen-server")
        print("Версия", version, "выложена")


if __name__ == "__main__":
    main()
