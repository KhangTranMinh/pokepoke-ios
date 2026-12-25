#!/bin/sh
# Luật cấu trúc package (CLAUDE.md, "Cấu trúc thư mục"; plan.md §4). `make lint` chạy script này.
# Swift không chặn import một module phụ thuộc bắc cầu (không khai báo trong Package.swift): script này là chốt duy nhất.
set -e
cd "$(dirname "$0")/.."
SOURCES=Packages/PokePokeKit/Sources
status=0

fail() {
    echo "check-structure: $1"
    status=1
}

# --- Cây thư mục: chỉ các thư mục đã biết ---
# only <thư mục trong Sources> <regex tên con được phép>
only() {
    for child in "$SOURCES/$1"/*; do
        [ -d "$child" ] || continue
        echo "${child##*/}" | grep -qE "^($2)\$" || fail "$child: thư mục lạ (được phép: $2)"
    done
}
only . "Core|DesignSystem|Localization|Navigation|Business|Features|Embedded|App|TestSupport"
only Core "Types|Storage|Networking"
only Business "Domain|Data|SharedState" # Data = module AppData
only Embedded "Shared|[A-Za-z]+Host" # Shared = module EmbeddedShared
only Features "Feature[A-Za-z]+"
only App "AppShell"

# Tính năng có dữ liệu riêng = thư mục có `Domain/`: module <X>Domain, <X>Data, Feature<X>.
DATA_FEATURES=""
for dir in "$SOURCES"/Features/*; do
    [ -d "$dir/Domain" ] || [ -d "$dir/Data" ] || continue
    name=${dir##*/}
    DATA_FEATURES="$DATA_FEATURES ${name#Feature}"
    only "Features/$name" "Domain|Data|Presentation"
    for file in "$dir"/*.swift; do
        [ ! -e "$file" ] || fail "$file phải nằm trong Domain/, Data/ hoặc Presentation/"
    done
done

# --- Nhóm nào không được import module nào ---
# forbid <thư mục> <regex tên module> <lý do>
forbid() {
    found=$(grep -rnE "^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))? +)*((public|package|internal|private|fileprivate) +)?import +((struct|class|enum|protocol|func|typealias|var|let) +)?($2)([. ;]|\$)" \
        --include='*.swift' "$SOURCES/$1" || true)
    [ -z "$found" ] || fail "$3:
$found"
}

# Regex: module của các tính năng có dữ liệu riêng, trừ tính năng `$1` (rỗng = lấy hết). `$2`: các hậu tố.
split_modules() {
    result=""
    for x in $DATA_FEATURES; do
        [ "$x" = "$1" ] || result="$result|$x($2)"
    done
    echo "${result#|}"
}

FEATURES="Feature[A-Za-z]+|$(split_modules "" "Domain|Data")"
HOSTS="[A-Za-z]+Host|PokePokeRewards"
APP="AppShell|EmbeddedShared|$HOSTS|TestSupport"
ABOVE_CORE="DesignSystem|Localization|Navigation|Domain|AppData|SharedState|$FEATURES|$APP"

forbid Core "$ABOVE_CORE" "nhóm Core chỉ được import nhóm Core"
forbid Core/Types "Storage|Networking" "target Types không import target nào của package"
forbid Core/Storage "Networking" "target Storage chỉ được import Types"
for module in DesignSystem Localization Navigation; do
    forbid $module "AppData|Networking|SharedState|$FEATURES|$APP" \
        "$module không import AppData, Networking, SharedState, feature, Embedded, App"
done
forbid DesignSystem "Navigation|Domain" "DesignSystem không biết app có màn / model nào (nhận giá trị hoặc generic)"
forbid Business "DesignSystem|Localization|Navigation|$FEATURES|$APP" "nhóm Business không import UI, feature, Embedded, App"
PURE="Networking|Storage|AppData|SharedState|SwiftData|SwiftUI|UIKit|Observation"
forbid Business/Domain "$PURE" "Domain là Swift thuần"
forbid Business/SharedState "AppData|Networking" "SharedState không import AppData, Networking"
forbid Embedded "AppData|SharedState|$FEATURES|AppShell|TestSupport" "Embedded không import AppData, SharedState, feature, App"
# Framework của trang nhúng chỉ ở <X>Host: Shared và AppShell (kèm test) không kéo theo.
forbid Embedded/Shared "$HOSTS" "Embedded/Shared không import trang nhúng nào"
forbid App "$HOSTS" "AppShell không import trang nhúng nào (App target nối)"
# TestSupport chỉ dành cho test target.
for dir in Features App; do
    forbid $dir "TestSupport" "chỉ test target được import TestSupport"
done

# Feature không chia tầng, và tầng Presentation của feature có dữ liệu riêng: không tới dữ liệu / mạng.
NO_DATA="Networking|AppData|AppShell|EmbeddedShared|$HOSTS"
for dir in "$SOURCES"/Features/*; do
    name=${dir##*/}
    x=${name#Feature}
    others=$(split_modules "$x" "Domain|Data")
    # `Feature[A-Za-z]+` gồm cả chính nó, nhưng một module không tự import mình.
    other="Feature[A-Za-z]+${others:+|$others}"
    if [ -d "$dir/Domain" ] || [ -d "$dir/Data" ]; then
        forbid "Features/$name/Domain" "$PURE|DesignSystem|Localization|Navigation|${x}Data|$other|$APP" \
            "$name/Domain là Swift thuần"
        forbid "Features/$name/Data" \
            "DesignSystem|Localization|Navigation|SharedState|SwiftUI|UIKit|Observation|$other|$APP" \
            "$name/Data không import UI, store, feature khác, App"
        forbid "Features/$name/Presentation" "$NO_DATA|${x}Data|$other" \
            "$name/Presentation không import Networking, AppData, ${x}Data, feature khác, App"
    else
        forbid "Features/$name" "$NO_DATA|$other" "feature không import Networking, AppData, *Data, feature khác, App"
    fi
done

# --- Nhóm Core không chứa hiểu biết về app này (đường dẫn, header, mã lỗi, tên tính năng của backend) ---
APP_WORDS='v1/|X-App|X-Device|X-Installation|X-Session|pokepoke|pokemon|favourite|quiz|credit|heartbeat|feature_disabled|update_required|token_expired|api\.md'
found=$(grep -rniE "$APP_WORDS" "$SOURCES/Core" || true)
[ -z "$found" ] || fail "nhóm Core nhắc tới app (chuyển sang Business):
$found"

# --- Thư mục của tầng model / dữ liệu ---
# layout <thư mục trong Sources> <regex đường dẫn tương đối, không gồm .swift> <mô tả>
layout() {
    for file in $(find "$SOURCES/$1" -name '*.swift'); do
        echo "${file#"$SOURCES/$1"/}" | grep -qE "^($2)\.swift$" || fail "$file phải nằm trong $3"
    done
}
# Business: <Tính năng>/<Loại>/; Shared/ để phẳng (AppData có thêm Shared/Backend/: hiểu biết về backend).
layout Business/Domain "Shared/[^/]+|[A-Za-z]+/(Model|Repository)/[^/]+" "<Tính năng>/{Model,Repository}/ hoặc Shared/"
layout Business/Data "Shared/(Backend/)?[^/]+|[A-Za-z]+/(Remote|Local|Repository)/[^/]+" \
    "<Tính năng>/{Remote,Local,Repository}/ hoặc Shared/"
# Dữ liệu riêng của feature: <Loại>/ (tên tính năng đã là tên thư mục).
for x in $DATA_FEATURES; do
    layout "Features/Feature$x/Domain" "(Model|Repository)/[^/]+" "{Model,Repository}/"
    layout "Features/Feature$x/Data" "(Remote|Local|Repository)/[^/]+" "{Remote,Local,Repository}/"
done

# --- Tầng model / dữ liệu: mỗi file một kiểu chính (chỉ đếm khai báo không private ở cột 0) ---
# Được phép đi kèm: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính (file mang tên kiểu chính).
ALLOWED="
Business/Domain/Credit/Model/CreditEntry.swift
Business/Domain/Events/Model/UsageEvent.swift
Business/Domain/Pokemon/Model/EvolutionCondition.swift
Business/Domain/Pokemon/Model/PokemonStat.swift
Business/Domain/Store/Model/Payment.swift
Business/Domain/Store/Model/StoreTransaction.swift
Business/Data/Auth/Remote/DeviceSessionListDTO.swift
Business/Data/Favourite/Remote/FavouriteListDTO.swift
Features/FeatureQuiz/Domain/Model/Quiz.swift
Features/FeatureQuiz/Domain/Model/QuizAnswer.swift
Features/FeatureQuiz/Domain/Model/QuizBatch.swift
"
for file in $(find "$SOURCES/Business/Domain" "$SOURCES/Business/Data" "$SOURCES"/Features/*/Domain \
    "$SOURCES"/Features/*/Data -name '*.swift'); do
    name=${file#"$SOURCES"/}
    case "$ALLOWED" in *"
$name
"*) continue ;; esac
    count=$(grep -cE '^(@[A-Za-z]+ +)*((public|internal|final|nonisolated|indirect) +)*(struct|class|enum|actor|protocol) ' "$file" || true)
    if [ "$count" -gt 1 ]; then
        fail "$file khai báo $count kiểu, tách mỗi kiểu một file (hoặc thêm vào danh sách được phép)"
    fi
done
exit $status
