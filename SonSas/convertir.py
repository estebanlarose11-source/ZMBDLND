"""Crée les WAV pour Unreal dans un nouveau dossier."""
import subprocess
from pathlib import Path

if __name__ == "__main__":
    sources = sorted(Path(__file__).parent.glob("S_*.ogg"))
    if len(sources) != 9:
        raise SystemExit("Pack incomplet, neuf sons attendus.")
    dossier = Path("WAV_Sas")
    dossier.mkdir(exist_ok=False)
    for source in sources:
        subprocess.run(["ffmpeg", "-v", "error", "-n", "-i", str(source),
                        "-ar", "48000", "-ac", "1", "-c:a", "pcm_s16le",
                        str(dossier / (source.stem + ".wav"))], check=True)
