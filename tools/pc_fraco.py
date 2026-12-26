#!/usr/bin/env python3
"""Mede o EpiPixel como se este computador fosse mais fraco (só Linux, sem senha de administrador).

    tools/pc_fraco.py                         mede todos os perfis, no Linux e no navegador
    tools/pc_fraco.py --perfil fraco --onde linux
    tools/pc_fraco.py --perfil fraco -- build/linux/EpiPixel.x86_64     abre um programa qualquer no perfil

Como imita: prende o programa a poucos núcleos; em cada um, um processo que só gasta tempo divide o núcleo
com ele, na proporção que deixa a velocidade pedida; limita a memória, sem swap; e, com `placa` falso,
desenha pelo processador. A velocidade obtida é medida antes, nas mesmas condições.
Não imita: cache e memória mais lentas, disco lento, aquecimento e a placa de vídeo integrada, que fica
entre os dois extremos medidos (placa desta máquina e nenhuma)."""
import argparse, functools, http.server, json, math, os, re, shutil, signal, subprocess, sys, tempfile, threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", str(Path.home() / ".godot_projects/Godot_v4.8-stable_linux.x86_64"))
# velocidade: de um núcleo, em relação ao mais rápido desta máquina. memoria: do programa, em MB.
PROFILES = {
    "este": dict(nucleos=None, velocidade=None, memoria=None, placa=True),
    "medio": dict(nucleos=4, velocidade=0.50, memoria=4096, placa=True),
    "fraco": dict(nucleos=2, velocidade=0.25, memoria=2048, placa=True),
    "fraco_sem_placa": dict(nucleos=2, velocidade=0.25, memoria=2048, placa=False),
}
LIMIT = 1800  # segundos por medição
WORK = """
import time
def work():
    t, x = time.perf_counter(), 0
    for i in range(3000000): x += i * i % 7
    return time.perf_counter() - t
print(min(work() for _ in range(3)))"""


def speed_time(prefix):
    """Tempo de uma conta fixa (o melhor de três)."""
    return float(subprocess.check_output([*prefix, sys.executable, "-c", WORK]))


class Weak:
    """Um computador mais fraco: escolhe os núcleos, calcula quanto ocupá-los e mede a velocidade obtida."""
    def __init__(self, profile):
        self.p, self.cpus, self.speed, self.units = profile, None, 1.0, []
        if profile["nucleos"] is None:
            return
        cpus = sorted(os.sched_getaffinity(0))
        times = {c: speed_time(["taskset", "-c", str(c)]) for c in cpus}
        best = min(times.values())
        # Um por núcleo físico, começando pelos mais lentos.
        core = {c: Path(f"/sys/devices/system/cpu/cpu{c}/topology/thread_siblings_list").read_text() for c in cpus}
        chosen, seen = [], set()
        for c in sorted(cpus, key=lambda c: -times[c]):
            if core[c] not in seen:
                chosen.append(c)
                seen.add(core[c])
        self.cpus = chosen[: profile["nucleos"]]
        share = min(0.99, profile["velocidade"] * times[self.cpus[0]] / best)
        # Cada ponto de `nice` muda em 1,25 vez a parte do núcleo que cabe a cada processo.
        self.nice = round(math.log((1 - share) / share) / math.log(1.25))
        self.speed = best / speed_time(self.command([]))

    def command(self, cmd):
        """Programa e ocupantes no mesmo grupo: entre grupos, o sistema dividiria o tempo por grupo.
        Os ocupantes param sozinhos quando o programa termina."""
        if self.cpus is None:
            return cmd
        unit = f"epipixel-fraco-{os.getpid()}-{len(self.units)}"
        self.units.append(unit)
        busy = "".join(f"nice -n {max(0, -self.nice)} taskset -c {c} sh -c 'while kill -0 $0; do :; done' $$ >/dev/null 2>&1 & " for c in self.cpus)
        run = f'{busy}exec nice -n {max(0, self.nice)} taskset -c {",".join(map(str, self.cpus))} "$@"'
        return ["systemd-run", "--user", "--scope", "-q", f"--unit={unit}", "-p", f"MemoryMax={self.p['memoria']}M",
                "-p", "MemorySwapMax=0", "sh", "-c", run, "sh", *cmd]

    def stop(self):
        for unit in self.units:
            subprocess.run(["systemctl", "--user", "stop", unit + ".scope"], stderr=subprocess.DEVNULL)

    def env(self):
        env = dict(os.environ)
        if not self.p["placa"]:
            env.update(LIBGL_ALWAYS_SOFTWARE="1", __GLX_VENDOR_LIBRARY_NAME="mesa")
        return env


def build(folder, extra):
    """Exporta uma cópia do projeto que abre na medição."""
    src = folder / "projeto"
    src.mkdir()
    files = subprocess.check_output(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, text=True).splitlines()
    for f in files:
        if not f.startswith(("docs/", "tests/", "ref_files/", "build/")) and (ROOT / f).is_file():
            (src / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(ROOT / f, src / f)
    p = src / "project.godot"
    text, n = re.subn(r'run/main_scene=".*"', 'run/main_scene="res://tools/medicao.tscn"', p.read_text())
    assert n == 1
    for setting in extra:
        section, line = setting.split(":", 1)
        text = text.replace(f"[{section}]\n", f"[{section}]\n\n{line}\n", 1)
    p.write_text(text)
    p = src / "export_presets.cfg"
    p.write_text(p.read_text().replace("tools/*,", ""))
    subprocess.run([GODOT, "--headless", "--path", src, "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for preset, out in (("Linux", "linux/EpiPixel.x86_64"), ("Web", "web/index.html")):
        (folder / out).parent.mkdir()
        subprocess.run([GODOT, "--headless", "--path", src, "--export-release", preset, folder / out], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    def log_message(self, *_):
        pass


def measure(weak, where, folder):
    """Roda a medição e devolve os resultados na ordem."""
    server = None
    if where == "linux":
        # O Godot conta os núcleos da máquina, não os permitidos: sem isto, abriria threads demais.
        (folder / "linux/override.cfg").write_text(f"[threading]\n\nworker_pool/max_threads={weak.p['nucleos'] or -1}\n")
        cmd = [str(folder / "linux/EpiPixel.x86_64"), "--resolution", "1280x720"]
    else:
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Handler, directory=folder / "web"))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        gpu = ["--use-angle=gl", "--ignore-gpu-blocklist"] if weak.p["placa"] else ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"]
        cmd = ["google-chrome", f"--user-data-dir={tempfile.mkdtemp(dir=folder)}", "--no-first-run", "--window-size=1280,807",
               "--headless=new", "--enable-logging=stderr", *gpu, f"http://127.0.0.1:{server.server_port}/index.html"]
    env = weak.env()
    env["XDG_DATA_HOME"] = str(folder / "dados")
    proc = subprocess.Popen(weak.command(cmd), env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                            errors="replace", start_new_session=True)
    timer = threading.Timer(LIMIT, lambda: os.killpg(proc.pid, signal.SIGTERM))
    timer.start()
    out, tail = [], []
    group = None
    for line in proc.stdout:
        tail = (tail + [line])[-15:]
        if "MEDIDA" not in line:
            continue
        if "MEDIDA FIM" in line:
            out.append({"o_que": "fim"})
            break
        found = re.search(r"MEDIDA (\{.*?\})", line)
        out.append(json.loads(found.group(1).replace('\\"', '"')))
        print("   ", json.dumps(out[-1], ensure_ascii=False), flush=True)
        group = Path("/sys/fs/cgroup" + Path(f"/proc/{proc.pid}/cgroup").read_text().split("::")[1].strip())
        if weak.cpus is not None and (group / "memory.peak").exists():
            peak = int((group / "memory.peak").read_text()) / 2**20
    if weak.cpus is not None and group is not None:
        print(f"    memória no pico: {peak:.0f} MB")
        out.append({"o_que": "memoria", "mb": peak})
    if not out or not any(r["o_que"] == "fim" for r in out):
        print("    NÃO TERMINOU. Últimas linhas:\n" + "".join(tail))
    timer.cancel()
    try:
        os.killpg(proc.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    weak.stop()
    proc.wait()
    if server:
        server.shutdown()
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--perfil", action="append", choices=PROFILES)
    ap.add_argument("--onde", action="append", choices=["linux", "navegador"])
    ap.add_argument("--ajuste", action="append", default=[], metavar="SEÇÃO:LINHA", help="muda o project.godot da cópia medida")
    ap.add_argument("--saida", help="grava os resultados neste JSON")
    ap.add_argument("programa", nargs="*")
    args = ap.parse_args()
    if args.programa:
        weak = Weak(PROFILES[(args.perfil or ["fraco"])[0]])
        print(f"núcleos {weak.cpus}, velocidade por núcleo {weak.speed:.0%}", flush=True)
        try:
            return subprocess.run(weak.command(args.programa), env=weak.env()).returncode
        finally:
            weak.stop()
    results = []
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        folder = Path(tmp)
        print("Gerando os programas de medição...", flush=True)
        build(folder, args.ajuste)
        for name in args.perfil or PROFILES:
            weak = Weak(PROFILES[name])
            for where in args.onde or ["linux", "navegador"]:
                print(f"== {name}, {where}: núcleos {weak.cpus or 'todos'}, velocidade por núcleo {weak.speed:.0%}", flush=True)
                results.append({"perfil": name, "onde": where, "velocidade": weak.speed, "ajustes": args.ajuste,
                                "medidas": measure(weak, where, folder)})
                if args.saida:
                    Path(args.saida).write_text(json.dumps(results, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    sys.exit(main())
