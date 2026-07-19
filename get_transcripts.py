import os
import subprocess
import re
import json

PLAYLIST_URL = "https://www.youtube.com/playlist?list=PLD8I9vPmsYXxR_Qt36EbquMkYTOZbXWpM"
OUTPUT_DIR = "transcripts"
MASTER_FILE = "Anguttara_Nikaya_Transcripts.md"

def clean_vtt(vtt_content):
    lines = vtt_content.splitlines()
    cleaned_lines = []
    prev_line = ""

    for line in lines:
        # Skip metadata and empty lines
        if not line or "WEBVTT" in line or "Kind:" in line or "Language:" in line or "-->" in line:
            continue

        # Remove HTML-like tags
        line = re.sub(r'<[^>]+>', '', line)
        line = line.strip()

        if line and line != prev_line:
            cleaned_lines.append(line)
            prev_line = line

    return " ".join(cleaned_lines)

def main():
    if not os.path.exists(OUTPUT_DIR):
        os.makedirs(OUTPUT_DIR)

    print(f"Fetching video list from playlist...")
    cmd = [
        "yt-dlp",
        "--dump-json",
        "--flat-playlist",
        PLAYLIST_URL
    ]
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        print("Error fetching playlist info")
        return

    videos = []
    for line in result.stdout.splitlines():
        videos.append(json.loads(line))

    print(f"Found {len(videos)} videos. Starting transcript downloads...")

    with open(MASTER_FILE, "w", encoding="utf-8") as master:
        master.write(f"# Anguttara Nikaya Playlist Transcripts\n\n")
        master.write(f"Source: {PLAYLIST_URL}\n\n")

        for i, video in enumerate(videos):
            title = video.get("title", f"Video {i+1}")
            video_id = video.get("id")
            url = f"https://www.youtube.com/watch?v={video_id}"

            print(f"[{i+1}/{len(videos)}] Processing: {title} ({video_id})")

            # Download auto-subs
            sub_file_base = os.path.join(OUTPUT_DIR, f"{video_id}")
            subprocess.run([
                "yt-dlp",
                "--write-auto-subs",
                "--skip-download",
                "--sub-format", "vtt",
                "--sub-langs", "en.*",
                "--output", sub_file_base,
                url
            ], capture_output=True)

            # Find the downloaded vtt file (it will have .en.vtt or .en-orig.vtt etc)
            vtt_path = None
            for f in os.listdir(OUTPUT_DIR):
                if f.startswith(video_id) and f.endswith(".vtt"):
                    vtt_path = os.path.join(OUTPUT_DIR, f)
                    break

            if vtt_path and os.path.exists(vtt_path):
                with open(vtt_path, "r", encoding="utf-8") as f:
                    content = f.read()

                text = clean_vtt(content)

                master.write(f"## {title}\n\n")
                master.write(f"Video URL: {url}\n\n")
                master.write(text + "\n\n")
                master.write("---\n\n")

                # Optionally delete the vtt file to save space
                os.remove(vtt_path)
            else:
                print(f"  Warning: No transcript found for {video_id}")
                master.write(f"## {title}\n\n")
                master.write(f"Video URL: {url}\n\n")
                master.write("_Transcript not available_\n\n")
                master.write("---\n\n")

    print(f"Done! All transcripts saved to {MASTER_FILE}")

if __name__ == "__main__":
    main()
