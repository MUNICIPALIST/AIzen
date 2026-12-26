"""Выпуск новой версии игры.

Перед запуском подними config/version в project.godot и сохрани всё в git:
собирается именно то, что сохранено в git. Впиши версию в список обновлений
сайта (site/src/i18n/text.ts): сайт обновится вместе с игрой.

    python deploy/release.py            собрать и выложить обновление для игроков
    python deploy/release.py --server   ещё и обновить игровой сервер (игроков выкинет)
    python deploy/release.py --local D  только собрать и положить файлы в папку D
"""
import argparse, base64, gzip, hashlib, io, json, os, pathlib, re, shutil, subprocess, sys, tarfile, tempfile, time, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SSH_DIR = pathlib.Path.home() / ".ssh"
SIGN_KEY = SSH_DIR / "aizen_update_private.pem"
HOST = "ubuntu@56.228.131.45"
SSH_OPTIONS = ["-i", str(SSH_DIR / "id_ed25519_friends_srv"), "-o", "BatchMode=yes", "-o", "ConnectTimeout=10",
               "-o", "ServerAliveInterval=15"]
WEB_DIR = "/var/www/aizen"


def run(*command, **options):
    return subprocess.run([str(part) for part in command], check=True, **options)


def ssh(script):
    run("ssh", *SSH_OPTIONS, HOST, "set -e\n" + script)


def upload(folder, *files):
    """Копирует файлы на сервер. Если связь оборвалась, продолжает с того же места.
    Папка на сервере должна быть пустой: чужой огрызок продолжать нельзя."""
    for attempt in range(8):
        # reput дописывает недостающий конец, put начинает заново.
        # Чего ещё нет, того reput не найдёт, поэтому сначала спрашиваем.
        have = run("ssh", *SSH_OPTIONS, HOST, f"ls {folder}", capture_output=True, text=True).stdout.split()
        batch = "".join(f'{"reput" if path.name in have else "put"} "{path.as_posix()}" "{folder}/{path.name}"\n'
                        for path in files)
        result = subprocess.run(["sftp", "-q", *SSH_OPTIONS, "-b", "-", HOST], input=batch, text=True,
                                encoding="utf-8", stdout=subprocess.DEVNULL)
        if result.returncode == 0:
            break
        print("Связь оборвалась, продолжаю. Попытка", attempt + 2, flush=True)
        time.sleep(5)
    else:
        sys.exit("Файлы не загрузились: связь с сервером всё время обрывается.")
    # Файлы должны совпасть до последнего байта.
    sums = "".join(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n" for path in files)
    ssh(f"cd {folder}; sha256sum --quiet -c - <<'END'\n{sums}END")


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
    parser = argparse.ArgumentParser(description="Выпуск новой версии GrimSpire")
    parser.add_argument("--server", action="store_true", help="обновить и игровой сервер")
    parser.add_argument("--local", metavar="D", help="ничего не выкладывать, положить файлы в папку D")
    options = parser.parse_args()

    if run("git", "-C", ROOT, "status", "--porcelain", capture_output=True, text=True).stdout.strip():
        sys.exit("Есть изменения, не сохранённые в git. Сначала сохрани их.")

    # Сайт всегда рассказывает о последней версии: без записи о ней не выпускаем.
    new = re.search(r'config/version="([\d.]+)"', (ROOT / "project.godot").read_text("utf-8"))[1]
    if not options.local and (ROOT / "site/src/i18n/text.ts").read_text("utf-8").count(f"['{new}',") != 2:
        sys.exit(f"Добавь версию {new} в список обновлений сайта на двух языках: site/src/i18n/text.ts")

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
        exe = work / "GrimSpire.exe"
        godot(project, "--export-release", "Windows", exe)
        # Битую сборку выкладывать нельзя: у игроков она встанет вместо рабочей.
        check = subprocess.run([str(exe), "--headless", "--quit-after", "60", "--", "--updated"],
                               capture_output=True, timeout=90)
        if check.returncode != 0 or b"SCRIPT ERROR" in check.stdout + check.stderr:
            sys.exit("Собранная игра не запускается, ничего не выложено.")
        game = exe.read_bytes()
        packed = gzip.compress(game, 6)
        name = f"GrimSpire-{version}.gz"
        (out / name).write_bytes(packed)
        info = json.dumps({"version": version, "file": name, "size": len(packed),
                           "sha256": hashlib.sha256(packed).hexdigest(), "game_size": len(game)})
        (out / "latest.json").write_text(json.dumps({"info": info, "signature": sign(info)}), "utf-8")
        # Архив для нового игрока: его скачивают один раз.
        with zipfile.ZipFile(out / "GrimSpire.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            z.write(exe, "GrimSpire/GrimSpire.exe")
            z.write(project / "CREDITS.md", "GrimSpire/CREDITS.md")

        if options.local:
            shutil.copytree(out, options.local, dirs_exist_ok=True)
            print("Готово:", options.local)
            return

        print("Выкладываю", flush=True)
        ssh(f"mkdir -p {WEB_DIR}/new; rm -f {WEB_DIR}/new/*")
        upload(f"{WEB_DIR}/new", *sorted(out.iterdir()))
        # latest.json — последним: пока он старый, игроки не видят новую версию.
        ssh(f"cd {WEB_DIR}; mv new/{name} new/GrimSpire.zip .; mv new/latest.json .; rmdir new\n"
            # Старая ссылка на скачивание должна работать и после смены названия.
            "ln -sfn GrimSpire.zip AIzen.zip\n"
            f"ls -t GrimSpire-*.gz AIzen-*.gz 2>/dev/null | tail -n +4 | xargs -r rm --")

        if options.server:
            server = work / "aizen-server.x86_64"
            godot(project, "--export-release", "Linux Server", server)
            (work / "server.gz").write_bytes(gzip.compress(server.read_bytes(), 6))
            ssh("mkdir -p /tmp/aizen-upload; rm -f /tmp/aizen-upload/*")
            upload("/tmp/aizen-upload", work / "server.gz")
            ssh("gunzip -c /tmp/aizen-upload/server.gz | sudo tee /opt/aizen/new >/dev/null; rm -r /tmp/aizen-upload\n"
                "sudo chmod 755 /opt/aizen/new; sudo mv /opt/aizen/new /opt/aizen/aizen-server.x86_64\n"
                "sudo systemctl restart aizen-server; sleep 3; systemctl is-active aizen-server")
        print("Версия", version, "выложена, обновляю сайт", flush=True)
        run(sys.executable, ROOT / "deploy" / "site.py")


if __name__ == "__main__":
    main()
