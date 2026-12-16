#!/bin/sh
# In tên simulator iPhone đầu tiên có sẵn (vd. "iPhone 17"). Ghi đè bằng: make check SIM="iPhone 17"
xcrun simctl list devices available | grep -m1 -oE 'iPhone [^(]+' | sed 's/ *$//'
