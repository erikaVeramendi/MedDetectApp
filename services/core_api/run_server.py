import os
import sys

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
os.chdir(BASE_DIR)
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

import uvicorn
from init_postgres import main as init_db_main

if __name__ == "__main__":
    init_db_main()
    uvicorn.run("src.main:app", host="0.0.0.0", port=8000, reload=False)

