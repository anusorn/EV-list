import asyncio
from playwright.async_api import async_playwright
B='http://localhost:18790/'
S=[("?type=both&select=evat_chargeplus_0002",0,'13_unique_labels.png'),("?type=both&select=evat_spark_0075",0,'15_spark_sp.png')]
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
        for q,z,n in S:
            pg=await b.new_page(viewport={'width':390,'height':844});await pg.goto(B+q);await pg.wait_for_timeout(14000 if 'from' not in q else 25000)
            for _ in range(z):
                await pg.mouse.move(*((130,380) if 'from' in q else (195,420)));await pg.mouse.wheel(0,-300);await pg.wait_for_timeout(1500)
            await pg.wait_for_timeout(2500);await pg.screenshot(path=n);print(n);await pg.close()
        await b.close()
asyncio.run(main())
