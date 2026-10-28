export PATH=$HOME/sdk/flutter/bin:$PATH JAVA_HOME=$HOME/sdk/jdk ANDROID_HOME=$HOME/sdk/android
cd /workspace/ev_stations/flutter_app
flutter build web --release > web.log 2>&1
cd ../build_shots && true
~/sdk/pwenv/bin/python shoot.py > shoot.log 2>&1
cd ../flutter_app && flutter build apk --release > apk.log 2>&1
echo DONE >> apk.log
