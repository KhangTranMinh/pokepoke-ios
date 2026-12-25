#!/bin/sh
# Luật cấu trúc package (CLAUDE.md, "Cấu trúc thư mục"; plan.md §4). `make lint` chạy script này.
set -e
cd "$(dirname "$0")/.."
SOURCES=Packages/PokePokeKit/Sources
status=0

fail() {
    echo "check-structure: $1"
    status=1
}

# --- Nhóm target: mỗi thư mục của Sources là một nhóm (TestSupport đứng riêng) ---
for dir in "$SOURCES"/*; do
    case ${dir##*/} in
        Core | Common | Business | Features | App | TestSupport) ;;
        *) fail "$dir không thuộc nhóm nào (Core, Common, Business, Features, App)" ;;
    esac
done

# --- Nhóm nào không được import module nào ---
# forbid <thư mục> <regex tên module> <lý do>
forbid() {
    found=$(grep -rnE "^(@[A-Za-z_]+(\([^)]*\))? +)*((public|package|internal) +)?import +((struct|class|enum|protocol|func|typealias) +)?($2)([. ]|\$)" \
        --include='*.swift' "$SOURCES/$1" || true)
    [ -z "$found" ] || fail "$3:
$found"
}
UI_AND_APP="Feature[A-Za-z]+|AppShell|RewardsHost|TestSupport"
ABOVE_CORE="AppCommon|AppState|Navigation|DesignSystem|Localization|Domain|AppData|$UI_AND_APP"
forbid Core "$ABOVE_CORE" "nhóm Core chỉ được import nhóm Core"
forbid Core/Core "Networking" "target Core không import target nào của package"
forbid Common "AppData|$UI_AND_APP" "nhóm Common không import AppData, feature, App"
forbid Business "AppState|Navigation|DesignSystem|Localization|$UI_AND_APP" "nhóm Business không import UI, store, feature, App"
forbid Business/Domain "Networking|AppCommon|AppData|SwiftData|SwiftUI|UIKit|Observation" "Domain là Swift thuần"
forbid Features "Networking|AppCommon|AppData|$UI_AND_APP" "feature không import Networking, AppCommon, AppData, feature khác, App"

# --- Nhóm Core không chứa hiểu biết về app này (đường dẫn, header, mã lỗi, tên tính năng của backend) ---
APP_WORDS='v1/|X-App|X-Device|X-Installation|X-Session|pokepoke|pokemon|favourite|quiz|credit|heartbeat|feature_disabled|update_required|token_expired|api\.md'
found=$(grep -rniE "$APP_WORDS" "$SOURCES/Core" || true)
[ -z "$found" ] || fail "nhóm Core nhắc tới app (chuyển sang Common / Business):
$found"

# --- Domain / AppData: <Tính năng>/<Loại>/File.swift; Shared/ để phẳng ---
# layout <target> <regex các loại>
layout() {
    for file in $(find "$SOURCES/Business/$1" -name '*.swift'); do
        echo "${file#"$SOURCES/Business/$1"/}" | grep -qE "^(Shared/[^/]+|[A-Za-z]+/($2)/[^/]+)\.swift$" ||
            fail "$file phải nằm trong <Tính năng>/{$2}/ hoặc Shared/"
    done
}
layout Domain "Model|Repository"
layout AppData "Remote|Local|Repository"

# --- Domain / AppData: mỗi file một kiểu chính (chỉ đếm khai báo không private ở cột 0) ---
# Được phép đi kèm: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính (file mang tên kiểu chính).
ALLOWED="
Domain/Credit/Model/CreditEntry.swift
Domain/Events/Model/UsageEvent.swift
Domain/Pokemon/Model/EvolutionCondition.swift
Domain/Pokemon/Model/PokemonStat.swift
Domain/Quiz/Model/Quiz.swift
Domain/Quiz/Model/QuizAnswer.swift
Domain/Quiz/Model/QuizBatch.swift
Domain/Store/Model/Payment.swift
Domain/Store/Model/StoreTransaction.swift
AppData/Auth/Remote/DeviceSessionListDTO.swift
AppData/Favourite/Remote/FavouriteListDTO.swift
"
for file in $(find "$SOURCES/Business" -name '*.swift'); do
    name=${file#"$SOURCES"/Business/}
    case "$ALLOWED" in *"
$name
"*) continue ;; esac
    count=$(grep -cE '^(@[A-Za-z]+ +)*((public|internal|final|nonisolated|indirect) +)*(struct|class|enum|actor|protocol) ' "$file" || true)
    if [ "$count" -gt 1 ]; then
        fail "$file khai báo $count kiểu, tách mỗi kiểu một file (hoặc thêm vào danh sách được phép)"
    fi
done
exit $status
