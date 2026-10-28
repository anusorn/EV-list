import asyncio
from playwright.async_api import async_playwright
B='http://localhost:18790/'
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
        ctx=await b.new_context(viewport={'width':390,'height':844},geolocation={'latitude':13.7466,'longitude':100.5393},permissions=['geolocation'])
        pg=await ctx.new_page();await pg.goto(B+'?type=dc');await pg.wait_for_timeout(14000)
        await pg.mouse.click(333,44);await pg.wait_for_timeout(2500);await pg.screenshot(path='23_route_search_form.png');print('23',flush=True);await pg.close()
        pg=await ctx.new_page();await pg.goto(B+'?type=dc&select=evat_pttor_0001&nav=1');await pg.wait_for_timeout(22000)
        await pg.screenshot(path='24_navigate_from_my_location.png');print('24',flush=True);await pg.close()
        await b.close()
asyncio.run(main())
