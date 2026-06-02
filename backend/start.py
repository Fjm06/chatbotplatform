import os
import asyncio
import sys

# Use locally cached HuggingFace models — avoids hanging on startup when HF is unreachable
os.environ.setdefault('HF_HUB_OFFLINE', '1')
os.environ.setdefault('TRANSFORMERS_OFFLINE', '1')

if sys.platform == 'win32':
    asyncio.set_event_loop_policy(asyncio.WindowsProactorEventLoopPolicy())

import uvicorn

config = uvicorn.Config('open_webui.main:app', host='0.0.0.0', port=8080, loop='none')
server = uvicorn.Server(config)
server.run()
