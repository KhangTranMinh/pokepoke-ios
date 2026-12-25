#!/bin/sh
# Domain và AppData: file nằm trong thư mục tính năng, mỗi file một kiểu chính (CLAUDE.md, "Cấu trúc thư mục").
# Chỉ đếm khai báo không private ở cột 0; `make lint` chạy script này.
set -e
cd "$(dirname "$0")/.."
SOURCES=Packages/PokePokeKit/Sources
# Được phép đi kèm: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính (file mang tên kiểu chính).
ALLOWED="
Domain/Credit/CreditEntry.swift
Domain/Events/UsageEvent.swift
Domain/Pokemon/EvolutionCondition.swift
Domain/Pokemon/PokemonStat.swift
Domain/Quiz/Quiz.swift
Domain/Quiz/QuizAnswer.swift
Domain/Quiz/QuizBatch.swift
Domain/Store/Payment.swift
Domain/Store/StoreTransaction.swift
AppData/Auth/DeviceSessionListDTO.swift
AppData/Favourite/FavouriteListDTO.swift
"
status=0
for file in "$SOURCES"/Domain/*.swift "$SOURCES"/AppData/*.swift; do
    [ -e "$file" ] || continue
    echo "check-structure: $file nằm ngay ở gốc target, chuyển vào thư mục tính năng"
    status=1
done
for file in $(find "$SOURCES/Domain" "$SOURCES/AppData" -name '*.swift'); do
    name=${file#"$SOURCES"/}
    case "$ALLOWED" in *"
$name
"*) continue ;; esac
    count=$(grep -cE '^(@[A-Za-z]+ +)*((public|internal|final|nonisolated|indirect) +)*(struct|class|enum|actor|protocol) ' "$file" || true)
    if [ "$count" -gt 1 ]; then
        echo "check-structure: $file khai báo $count kiểu, tách mỗi kiểu một file (hoặc thêm vào danh sách được phép)"
        status=1
    fi
done
exit $status
