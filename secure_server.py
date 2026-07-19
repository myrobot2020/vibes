from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import FileResponse, HTMLResponse
import os

app = FastAPI()
SECRET_TOKEN = "vibes789"
FILES_DIR = r"C:\Users\ADMIN\Desktop\vibes\wireless_install"

@app.get("/", response_class=HTMLResponse)
def home():
    files = [f for f in os.listdir(FILES_DIR) if f.endswith('.apk')]
    links = "".join([
        f'<li><a href="/download/{f}?token={SECRET_TOKEN}" style="font-size: 24px; line-height: 2;">Download {f}</a></li>'
        for f in files
    ])

    html_content = f"""
    <html>
        <head>
            <title>Vibes App Hub</title>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>
                body {{ font-family: sans-serif; background: #121212; color: white; padding: 20px; }}
                a {{ color: #FF4444; text-decoration: none; }}
                li {{ margin-bottom: 10px; }}
            </style>
        </head>
        <body>
            <h1>🚀 Vibes App Hub</h1>
            <p>Scan or click to install for the first time:</p>
            <ul>{links}</ul>
        </body>
    </html>
    """
    return html_content

@app.get("/download/{{filename}}")
def download_file(filename: str, token: str = Query(...)):
    if token != SECRET_TOKEN:
        raise HTTPException(status_code=403, detail="Invalid Token")

    file_path = os.path.join(FILES_DIR, filename)
    if not os.path.exists(file_path):
        raise HTTPException(status_code=404, detail="File not found")

    return FileResponse(file_path)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8080)
