#!/bin/bash
# Temporary: samples the app when the iPhone was told to open or close more than 20 s ago and the app has not
# answered, twice, and then ends it.
name="$1"
while :; do
  step="$(cat /tmp/iron-passo.txt 2>/dev/null)"
  case "$step" in
    abrindo*|fechando*)
      age=$(( $(date +%s) - $(stat -f %m /tmp/iron-passo.txt) ))
      pid="$(pgrep -f 'IronFlow.app/IronFlow' | head -1)"
      if [ $age -ge 20 ] && [ -n "$pid" ]; then
        cpu="$(ps -o %cpu= -p "$pid")"; stamp="$(date +%H%M%S)"
        sample "$pid" 3 -mayDie -file "build/amostra-$name-$stamp-a.txt" > /dev/null 2>&1
        sleep 5; sample "$pid" 2 -mayDie -file "build/amostra-$name-$stamp-b.txt" > /dev/null 2>&1
        echo "AMOSTRA|$name|$stamp|$step|cpu $cpu|terminado $pid" >> build/amostras.txt
        echo "terminado" > /tmp/iron-passo.txt; kill -9 "$pid"
      fi;;
  esac
  sleep 2
done
