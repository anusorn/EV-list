export PATH=$HOME/sdk/flutter/bin:$PATH
cd /workspace/ev_stations/flutter_app && flutter analyze > an.log 2>&1 && flutter build web --release > web.log 2>&1
cd ../build_shots && ~/sdk/pwenv/bin/python shoot3.py > s3.log 2>&1; echo DONE >> s3.log
