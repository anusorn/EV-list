import asyncio
from playwright.async_api import async_playwright
B='http://localhost:18790/?type=both&view='
S=[("13.0,100.9,5.4","16_thailand_overview.png"),("18.6,99.6,7.2","17_region_north.png"),("14.6,100.4,7.6","18_region_central.png"),
("16.0,103.4,7.0","19_region_northeast.png"),("8.6,99.4,6.9","20_region_south.png"),("13.2,101.7,7.8","21_region_east.png"),("14.3,99.0,7.3","22_region_west.png")]
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
        for v,n in S:
            pg=await b.new_page(viewport={'width':390,'height':844});await pg.goto(B+v);await pg.wait_for_timeout(16000)
            await pg.screenshot(path=n);print(n,flush=True);await pg.close()
        await b.close()
asyncio.run(main())
