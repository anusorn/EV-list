import markdown, pathlib, asyncio
from playwright.async_api import async_playwright
D = pathlib.Path(__file__).resolve().parent
CSS = """@import url('https://fonts.googleapis.com/css2?family=Sarabun:wght@400;700&family=Noto+Sans+Mono&display=swap');
body{font-family:'Sarabun',sans-serif;font-size:12pt;line-height:1.55;margin:0}
code,pre{font-family:'Noto Sans Mono','Sarabun',monospace;font-size:9.5pt;background:#f3f3f3}
pre{padding:8px;white-space:pre-wrap;font-size:6.6pt}
table{border-collapse:collapse;width:100%;margin:8px 0}td,th{border:1px solid #bbb;padding:4px 6px;vertical-align:top}
img{max-height:520px;max-width:100%;border:1px solid #ccc}h1,h2{color:#5a3e2b}h2,h3{page-break-after:avoid}tr,img{page-break-inside:avoid}
td code{overflow-wrap:anywhere}
img[src*="program_flow"]{max-height:960px;border:none;display:block;margin:0 auto}"""
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        pg = await b.new_page()
        for n in ['TECHNICAL', 'USER_MANUAL', 'DATA_SOURCES']:
            import re
            src = re.sub(r'```mermaid\n.*?```\n', '', (D/f'{n}.md').read_text('utf-8'), flags=re.S)  # PDF uses rendered PNG
            body = markdown.markdown(src, extensions=['tables','fenced_code'])
            h = D/f'.{n}.html'
            h.write_text(f'<html><head><meta charset="utf-8"><style>{CSS}</style></head><body>{body}</body></html>','utf-8')
            await pg.goto(h.as_uri(), wait_until='networkidle')
            await pg.evaluate('document.fonts.ready')
            await pg.pdf(path=str(D/f'{n}.pdf'), format='A4', print_background=True, margin={'top':'15mm','bottom':'15mm','left':'14mm','right':'14mm'})
            h.unlink(); print(n, 'ok')
        await b.close()
asyncio.run(main())
