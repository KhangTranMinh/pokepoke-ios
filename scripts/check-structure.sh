#!/bin/sh
# Luật cấu trúc package (CLAUDE.md, "Cấu trúc thư mục"; plan.md §4). `make lint` chạy script này.
# Swift không chặn import một module phụ thuộc bắc cầu (không khai báo trong Package.swift): script này là chốt duy nhất.
set -e
cd "$(dirname "$0")/.."
SOURCES=Packages/PokePokeKit/Sources
TESTS=Packages/PokePokeKit/Tests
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
        # Thư mục rỗng (git không giữ) không tính.
        [ -n "$(find "$child" -type f ! -name .DS_Store)" ] || continue
        echo "${child##*/}" | grep -qE "^($2)\$" || fail "$child: thư mục lạ (được phép: $2)"
    done
}
only . "Core|DesignSystem|Localization|Navigation|ServerRules|Business|Features|Embedded|AppShell|TestSupport"
only Core "Types|Storage|Networking"
only Business "[A-Z][A-Za-z]+" # phần của riêng một feature nằm trong Features/Feature<X>/
only DesignSystem "Theme|Icon|Components|Resources"
only DesignSystem/Components "State|Image|Pokemon|Layout"
for file in "$SOURCES"/DesignSystem/*.swift "$SOURCES"/DesignSystem/Components/*.swift; do
    [ ! -e "$file" ] || fail "$file phải nằm trong Theme/, Icon/ hoặc Components/{State,Image,Pokemon,Layout}/"
done
only Embedded "Shared|[A-Za-z]+Host" # Shared = module EmbeddedShared
only Features "Feature[A-Za-z]+"

# Mọi feature: Domain/ (module <X>Domain), Data/ (<X>Data), Presentation/ (Feature<X>); chỉ có tầng cần.
DOMAIN_FEATURES=""
DATA_FEATURES=""
for dir in "$SOURCES"/Features/*; do
    name=${dir##*/}
    only "Features/$name" "Domain|Data|Presentation"
    for file in "$dir"/*.swift; do
        [ ! -e "$file" ] || fail "$file phải nằm trong Domain/, Data/ hoặc Presentation/"
    done
    [ ! -d "$dir/Domain" ] || DOMAIN_FEATURES="$DOMAIN_FEATURES ${name#Feature}"
    [ ! -d "$dir/Data" ] || DATA_FEATURES="$DATA_FEATURES ${name#Feature}"
done

# Presentation/: một màn → View, ViewModel nằm thẳng ở đây + Components/. Từ hai màn (đếm *View.swift ngoài
# Components/) → mỗi màn một thư mục <Màn>/<Màn>View.swift [+ Components/]; file nhiều màn dùng chung ở ngoài.
for dir in "$SOURCES"/Features/*/Presentation; do
    screens=$(find "$dir" -name '*View.swift' ! -path '*/Components/*')
    path=${dir#"$SOURCES"/}
    if [ "$(echo "$screens" | grep -c .)" -le 1 ]; then
        only "$path" "Components"
        continue
    fi
    for file in $screens; do
        relative=${file#"$dir"/}
        screen=${relative%%/*}
        [ "$relative" = "$screen/${screen}View.swift" ] || fail "$file: nhiều màn thì phải là Presentation/<Màn>/<Màn>View.swift"
    done
    for file in "$dir"/*ViewModel.swift; do
        [ ! -e "$file" ] || fail "$file: nhiều màn thì ViewModel nằm trong Presentation/<Màn>/"
    done
    for child in "$dir"/*/; do
        child=${child%/}
        [ "${child##*/}" = Components ] || only "$path/${child##*/}" "Components"
    done
done

# --- Luật import ---
# Phần đứng trước tên module trong một dòng import.
IMPORT='[[:space:]]*(@[A-Za-z_]+(\([^)]*\))? +)*((public|package|internal|private|fileprivate) +)?import +((struct|class|enum|protocol|func|typealias|var|let) +)?'

# forbid <thư mục> <regex tên module bị cấm> <lý do>
forbid() {
    found=$(grep -rnE "^$IMPORT($2)([. ;]|\$)" --include='*.swift' "$SOURCES/$1" || true)
    [ -z "$found" ] || fail "$3:
$found"
}

# allow <thư mục> <regex tên module được phép> <lý do>: import module ngoài danh sách là lỗi.
allow() {
    found=$(grep -rnE "^$IMPORT[A-Za-z_]" --include='*.swift' "$SOURCES/$1" |
        grep -vE "^[^:]+:[0-9]+:$IMPORT($2)([. ;]|\$)" || true)
    [ -z "$found" ] || fail "$3:
$found"
}

# Regex tên module: modules <hậu tố> <tên feature>...
modules() {
    suffix=$1
    shift
    result=""
    for x in "$@"; do
        result="$result|$x$suffix"
    done
    echo "${result#|}"
}

# Mảng dùng chung nhiều feature: Business/<X>/{Domain,Data}, cùng hình dạng với feature, không có Presentation.
BUSINESS=""
for dir in "$SOURCES"/Business/*; do
    name=${dir##*/}
    only "Business/$name" "Domain|Data"
    for file in "$dir"/*.swift; do
        [ ! -e "$file" ] || fail "$file phải nằm trong Domain/ hoặc Data/"
    done
    BUSINESS="$BUSINESS $name"
done
BUSINESS_DOMAINS=$(modules Domain $BUSINESS)
BUSINESS_DATAS=$(modules Data $BUSINESS)

DOMAINS=$(modules Domain $DOMAIN_FEATURES) # <X>Domain của mọi feature
DATAS=$(modules Data $DATA_FEATURES)       # <X>Data của mọi feature (không gồm <X>Data của Business)
SCREENS="Feature[A-Za-z]+"
HOSTS="[A-Za-z]+Host|PokePokeRewards|PokePokeCollection"
APP="AppShell|EmbeddedShared|$HOSTS|TestSupport"
FEATURES="$SCREENS|$DOMAINS|$DATAS"
ABOVE_CORE="DesignSystem|Localization|Navigation|ServerRules|$BUSINESS_DOMAINS|$BUSINESS_DATAS|$FEATURES|$APP"

forbid Core "$ABOVE_CORE" "nhóm Core chỉ được import nhóm Core"
forbid Core/Types "Storage|Networking" "target Types không import target nào của package"
forbid Core/Storage "Networking" "target Storage chỉ được import Types"
for module in DesignSystem Localization; do
    forbid $module "$BUSINESS_DATAS|Networking|ServerRules|$FEATURES|$APP" "$module không import $BUSINESS_DATAS, Networking, ServerRules, feature, Embedded, AppShell"
done
forbid DesignSystem "Navigation|$BUSINESS_DOMAINS" "DesignSystem không biết app có màn / model nào (nhận giá trị hoặc generic)"
# Navigation cần tên màn gửi lên server (ScreenName) và cờ tính năng (AppFeature), không cần gì khác của feature.
allow Navigation "Foundation|Observation|Types|$BUSINESS_DOMAINS|AnalyticsDomain|FlagDomain" \
    "Navigation chỉ được import Types, $BUSINESS_DOMAINS, AnalyticsDomain, FlagDomain"
forbid Business "DesignSystem|Localization|Navigation|ServerRules|$FEATURES|$APP" \
    "nhóm Business không import UI, ServerRules, feature, Embedded, AppShell"
# Quy ước của server mình: chỉ AppShell và TestSupport dùng.
allow ServerRules "Foundation|Networking" "ServerRules chỉ được import Networking"
for x in $BUSINESS; do
    allow "Business/$x/Domain" "Foundation|Types" "Business/$x/Domain là Swift thuần, chỉ dùng Types"
done
forbid Embedded "$BUSINESS_DATAS|ServerRules|$FEATURES|AppShell|TestSupport" "Embedded không import $BUSINESS_DATAS, ServerRules, feature, AppShell"
# Framework của trang nhúng chỉ ở <X>Host: Shared và AppShell (kèm test) không kéo theo.
forbid Embedded/Shared "$HOSTS" "Embedded/Shared không import trang nhúng nào"
forbid AppShell "$HOSTS" "AppShell không import trang nhúng nào (App target nối)"
forbid TestSupport "$SCREENS|$DATAS" "TestSupport chỉ dùng <X>Domain, $BUSINESS_DATAS và Core"
# TestSupport chỉ dành cho test target.
for dir in Features AppShell; do
    forbid $dir "TestSupport" "chỉ test target được import TestSupport"
done

# <X>Domain: Swift thuần (được Observation, os, Synchronization cho store).
PURE="Foundation|Observation|os|Synchronization|Types|Storage|$BUSINESS_DOMAINS|$DOMAINS"
for x in $DOMAIN_FEATURES; do
    allow "Features/Feature$x/Domain" "$PURE" "Feature$x/Domain chỉ được import $PURE"
done
# <X>Data: không UI, không <Y>Data của feature khác.
for x in $DATA_FEATURES; do
    data="Foundation|SwiftData|os|Synchronization|Types|Storage|Networking|$BUSINESS_DOMAINS|$BUSINESS_DATAS|$DOMAINS"
    allow "Features/Feature$x/Data" "$data" "Feature$x/Data chỉ được import $data"
done
# Màn (Presentation): không tới dữ liệu / mạng / feature khác.
NO_DATA="Networking|ServerRules|$BUSINESS_DATAS|$DATAS|$SCREENS|AppShell|EmbeddedShared|$HOSTS"
for dir in "$SOURCES"/Features/*/Presentation; do
    screen=${dir#"$SOURCES"/Features/}
    forbid "Features/$screen" "$NO_DATA" "$screen không import Networking, ServerRules, $BUSINESS_DATAS, <X>Data, feature khác, AppShell"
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
for x in $BUSINESS; do
    layout "Business/$x/Domain" "(Model|Repository|State)/[^/]+" "{Model,Repository,State}/"
    layout "Business/$x/Data" "(Remote|Local|Repository)/[^/]+" "{Remote,Local,Repository}/"
done
# AppShell: chỉ RootView.swift ở gốc; màn của feature giữ ViewModel của mình, không có wrapper ở đây.
layout AppShell "RootView|(Config|Container|CrossPlatform|Lifecycle|System)/[^/]+" \
    "RootView.swift hoặc {Config,Container,CrossPlatform,Lifecycle,System}/"
# Phần nối trang đa nền tảng gom ở AppShell/CrossPlatform/ (RootView chỉ nhận hàm dựng trang).
found=$(grep -rlE "^${IMPORT}EmbeddedShared" --include='*.swift' "$SOURCES/AppShell" |
    grep -vE "^$SOURCES/AppShell/(RootView\.swift|CrossPlatform/[^/]+)$" || true)
[ -z "$found" ] || fail "nối trang đa nền tảng phải nằm trong AppShell/CrossPlatform/:
$found"
# Test của AppShell chia thư mục như AppShell.
for file in $(find "$TESTS/AppShellTests" -name '*.swift'); do
    echo "${file#"$TESTS"/AppShellTests/}" | grep -qE '^(Config|Container|CrossPlatform|Lifecycle|System)/[^/]+$' ||
        fail "$file phải nằm trong {Config,Container,CrossPlatform,Lifecycle,System}/"
done
# "Store" chỉ là object giữ trạng thái / nơi lưu dữ liệu (đứng cuối tên: CreditStore); thứ trả bằng tiền thật là "Payment".
found=$(grep -rnE '\b(struct|class|enum|actor|protocol) (Fake)?Store[A-Z]|"(me_)?store_|(^|[^A-Za-z0-9_)])\.store\b' --include='*.swift' "$SOURCES" "$TESTS" || true)
[ -z "$found" ] || fail "tính năng trả tiền đặt tên Payment, không phải Store:
$found"
# Thư mục test không để quá nhiều file nằm phẳng.
MAX_TEST_FILES=10
for dir in $(find "$TESTS" -type d); do
    count=$(find "$dir" -maxdepth 1 -name '*.swift' | wc -l | tr -d ' ')
    [ "$count" -le "$MAX_TEST_FILES" ] || fail "$dir có $count file nằm phẳng (tối đa $MAX_TEST_FILES): chia thư mục con như bên Sources"
done
# Tầng của feature: <Loại>/ (tên tính năng đã là tên thư mục). State/ = store dùng chung.
for x in $DOMAIN_FEATURES; do
    layout "Features/Feature$x/Domain" "(Model|Repository|State)/[^/]+" "{Model,Repository,State}/"
done
for x in $DATA_FEATURES; do
    layout "Features/Feature$x/Data" "(Remote|Local|Repository)/[^/]+" "{Remote,Local,Repository}/"
done

# --- Tầng model / dữ liệu và AppShell: mỗi file một kiểu chính (chỉ đếm khai báo không private ở cột 0) ---
# Được phép đi kèm: kiểu nhỏ chỉ tồn tại như một phần của kiểu chính, hoặc protocol cùng cài đặt thật duy nhất bé của nó
# (file mang tên kiểu chính).
ALLOWED="
AppShell/System/BackgroundTaskRunner.swift
AppShell/System/NotificationPermission.swift
Business/Pokemon/Domain/Model/EvolutionCondition.swift
Business/Pokemon/Domain/Model/PokemonStat.swift
Features/FeatureAnalytics/Domain/Model/UsageEvent.swift
Features/FeatureAuth/Data/Remote/DeviceSessionListDTO.swift
Features/FeatureCredit/Domain/Model/CreditEntry.swift
Features/FeatureFavourite/Data/Remote/FavouriteListDTO.swift
Features/FeatureQuiz/Domain/Model/Quiz.swift
Features/FeatureQuiz/Domain/Model/QuizAnswer.swift
Features/FeatureQuiz/Domain/Model/QuizBatch.swift
Features/FeaturePayment/Domain/Model/Payment.swift
Features/FeaturePayment/Domain/Model/PaymentTransaction.swift
"
for file in $(find "$SOURCES/AppShell" "$SOURCES"/Business/*/Domain "$SOURCES"/Business/*/Data "$SOURCES"/Features/*/Domain \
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
# --- Icon phụ: mọi id app biết (`AppIcon`) có file icon và được khai ở cả ba cấu hình ---
ICONS=$(sed -nE 's/^ *case ([a-z, ]+)$/\1/p' "$SOURCES/Features/FeatureAppearance/Domain/Model/AppIcon.swift" | tr -d ' ' | tr ',' ' ')
[ -n "$ICONS" ] || fail "không đọc được danh sách AppIcon"
for env in Dev QA Prod; do
    primary=AppIcon-$env
    [ "$env" != Prod ] || primary=AppIcon
    for id in $ICONS; do
        name=$primary-$(echo "$id" | awk '{ print toupper(substr($0, 1, 1)) substr($0, 2) }')
        [ -f "App/$name.icon/icon.json" ] || fail "thiếu App/$name.icon (chạy scripts/make-icons.swift)"
        grep -qE "^ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = (.* )?$name( |\$)" "configs/$env.xcconfig" ||
            fail "configs/$env.xcconfig chưa khai icon phụ $name"
    done
done
exit $status
