#!/bin/bash

# Get capacity
CAP=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null)
if [ -z "$CAP" ]; then
    CAP=$(upower -i /org/freedesktop/UPower/devices/battery_BAT0 2>/dev/null | grep percentage | awk '{print $2}' | tr -d '%')
fi

# Get status
STATUS=$(cat /sys/class/power_supply/BAT0/status 2>/dev/null)
if [ -z "$STATUS" ]; then
    STATUS=$(upower -i /org/freedesktop/UPower/devices/battery_BAT0 2>/dev/null | grep state | awk '{print $2}')
fi

# Get Time Remaining (Verbleib)
TIME_REMAINING=$(upower -i /org/freedesktop/UPower/devices/battery_BAT0 2>/dev/null | grep -E "time to (empty|full)" | awk '{print $4, $5}')

# Formatter for icon
ICON="󰁹"
if [[ "$STATUS" == *"harging"* ]]; then
    ICON="󰂄"
elif [ "$CAP" -le 20 ]; then
    ICON="󰂃"
elif [ "$CAP" -le 50 ]; then
    ICON="󰁾"
elif [ "$CAP" -le 80 ]; then
    ICON="󰂁"
fi

# Final Output
if [ -n "$TIME_REMAINING" ]; then
    echo "$ICON $CAP% ($TIME_REMAINING)"
else
    echo "$ICON $CAP%"
fi
