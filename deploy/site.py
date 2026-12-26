"""Выкладывает сайт игры на https://aizen.jeanark.dev

    python deploy/site.py

Собирает папку site (нужен Node.js) и заменяет ею сайт на сервере.
Файлы игры и обновлений лежат в другой папке, их это не трогает.
"""
import io, os, pathlib, shutil, subprocess, tarfile

from release import HOST, ROOT, SSH_OPTIONS

SITE = ROOT / "site"
FOLDER = "/var/www/aizen-site"


def main():
    npm = shutil.which("npm")
    environment = {**os.environ, "ASTRO_TELEMETRY_DISABLED": "1"}
    if not (SITE / "node_modules").exists():
        subprocess.run([npm, "ci", "--no-fund", "--no-audit"], cwd=SITE, check=True)
    subprocess.run([npm, "run", "build"], cwd=SITE, check=True, env=environment)
    archive = io.BytesIO()
    with tarfile.open(fileobj=archive, mode="w:gz") as tar:
        tar.add(SITE / "dist", arcname=".")
    # Сначала распаковываем рядом, потом меняем папки местами: сайт не пропадает.
    script = f"""set -e
sudo rm -rf {FOLDER}.new {FOLDER}.old
sudo mkdir -p {FOLDER}.new
sudo tar xzf - -C {FOLDER}.new --no-same-owner
sudo chmod -R u=rwX,go=rX {FOLDER}.new
if [ -d {FOLDER} ]; then sudo mv {FOLDER} {FOLDER}.old; fi
sudo mv {FOLDER}.new {FOLDER}
sudo rm -rf {FOLDER}.old"""
    subprocess.run(["ssh", *SSH_OPTIONS, HOST, script], input=archive.getvalue(), check=True)
    print("Готово: https://aizen.jeanark.dev")


if __name__ == "__main__":
    main()
