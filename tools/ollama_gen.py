"""Send a prompt (plus optional file) to local Ollama; write replies to disk.

See OLLAMA-WORKFLOW.md. Output goes to out/ (git-ignored). Review before using.

Usage:
  python tools/ollama_gen.py --model qwen3:30b --prompt-file tools/prompts/story.txt --count 10 --out out/stories
  python tools/ollama_gen.py --model qwen3:8b --prompt "Write 5 TikTok captions" --context out/stories/01.md --out out/captions
"""
import argparse
import json
import pathlib
import re
import urllib.request

URL = "http://localhost:11434/api/generate"


def generate(model, prompt):
    think = "low" if model == "chip-research" else False
    body = json.dumps({"model": model, "prompt": prompt, "stream": False, "think": think}).encode()
    req = urllib.request.Request(URL, data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=900) as r:
        text = json.loads(r.read())["response"]
    # qwen3 can still emit reasoning, sometimes without the opening <think> tag; keep only what follows.
    if "</think>" in text:
        text = text.rsplit("</think>", 1)[1]
    return re.sub(r"<think>.*?</think>", "", text, flags=re.S).strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default="qwen3:30b",
                    choices=["qwen3:30b", "qwen3:8b", "qwen3.8:27b", "chip-research"])
    ap.add_argument("--prompt")
    ap.add_argument("--prompt-file")
    ap.add_argument("--context", help="file whose contents are appended to the prompt")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--topics", help="file with one topic per line; each fills {TOPIC} in the prompt (overrides --count)")
    ap.add_argument("--out", required=True, help="output folder")
    a = ap.parse_args()
    if not (a.prompt or a.prompt_file):
        ap.error("give --prompt or --prompt-file")

    prompt = a.prompt or pathlib.Path(a.prompt_file).read_text(encoding="utf-8")
    if a.context:
        prompt += "\n\n--- FILE: " + a.context + " ---\n" + pathlib.Path(a.context).read_text(encoding="utf-8")

    out = pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    topics = None
    if a.topics:
        topics = [t.strip() for t in pathlib.Path(a.topics).read_text(encoding="utf-8").splitlines() if t.strip()]
    jobs = [prompt.replace("{TOPIC}", t) for t in topics] if topics else [prompt] * a.count
    for i, job in enumerate(jobs, 1):
        path = out / f"{i:02d}.md"
        path.write_text(generate(a.model, job) + "\n", encoding="utf-8")
        print("wrote", path)


if __name__ == "__main__":
    main()
