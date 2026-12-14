#!/usr/bin/env bash
# Scaffolds a new buddy from a minimal working template (see "Adding a buddy" in CONTRIBUTING.md).
#
#   scripts/new-buddy.sh Fizz                write Character/Buddies/FizzBody.swift and add Fizz to
#                                            BuddyCharacter.builtIn
#   scripts/new-buddy.sh Fizz --pack <name>  write Packs/<name>/FizzBody.swift and list Fizz in that
#                                            pack's BuddyPack subclass (making one if the pack has none)
#
# The name is the buddy's type prefix (FizzBody, FizzPalette); its id is the same with a lowercase
# first letter ("fizz"). Then render the snapshots and make it your own.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCES="$ROOT/Sources/ClaudeBuddy"

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

name="" pack=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pack) [[ $# -ge 2 ]] || usage; pack="$2"; shift 2 ;;
    -h|--help) usage ;;
    -*) echo "Unknown option $1" >&2; usage ;;
    *) [[ -z $name ]] || usage; name="$1"; shift ;;
  esac
done
[[ -n $name ]] || usage
[[ $name =~ ^[A-Za-z][A-Za-z0-9]*$ ]] || { echo "The name must be letters and digits, starting with a letter: $name" >&2; exit 1; }

type="$(printf '%s' "${name:0:1}" | tr '[:lower:]' '[:upper:]')${name:1}"
id="$(printf '%s' "${name:0:1}" | tr '[:upper:]' '[:lower:]')${name:1}"

if [[ -n $pack ]]; then
  [[ $pack =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "Pack folder names are letters, digits, . _ and -: $pack" >&2; exit 1; }
  folder="$SOURCES/Packs/$pack"
else
  folder="$SOURCES/Character/Buddies"
fi
file="$folder/${type}Body.swift"

# Type names and ids share one module with every built-in buddy and installed pack.
[[ ! -e $file ]] || { echo "$file already exists" >&2; exit 1; }
if grep -rqE "(struct|enum|class) ${type}(Body|Palette)[^A-Za-z0-9]|static let ${id} = (CharacterSpec|Self)\(|id: \"${id}\"" "$SOURCES"; then
  echo "A buddy named $type (or with the id \"$id\") already exists" >&2
  exit 1
fi

mkdir -p "$folder"
sed -e "s/__Type__/$type/g" -e "s/__id__/$id/g" > "$file" <<'SWIFT'
import SwiftUI

enum __Type__Palette {
    static let top = Color(red: 0.66, green: 0.88, blue: 0.76)
    static let bottom = Color(red: 0.44, green: 0.76, blue: 0.60)
    static let outline = Color(red: 0.22, green: 0.44, blue: 0.34)
    static let ink = Color(red: 0.16, green: 0.22, blue: 0.20)
    static let sparkle = Color(red: 1.0, green: 0.80, blue: 0.30)
    static let drop = Color(red: 0.55, green: 0.78, blue: 1.0)
}

extension CharacterSpec {
    static let __id__ = CharacterSpec(
        name: "__Type__", body: __Type__Body.self, icon: BuddyIcons.draw__Type__,
        leftEye: CGPoint(x: 66, y: 88), rightEye: CGPoint(x: 94, y: 88), eyeSize: CGSize(width: 12, height: 15),
        ink: __Type__Palette.ink,
        cheeks: (CGPoint(x: 52, y: 102), CGPoint(x: 108, y: 102)),
        mouth: CGPoint(x: 80, y: 103),
        zAnchor: CGPoint(x: 120, y: 44), dotsAnchor: CGPoint(x: 140, y: 44), badgeAnchor: CGPoint(x: 122, y: 54),
        arm: ArmSpec(size: CGSize(width: 12, height: 24),
                     leftShoulder: CGPoint(x: 40, y: 106), rightShoulder: CGPoint(x: 120, y: 106),
                     fill: __Type__Palette.bottom, stroke: __Type__Palette.outline,
                     waveFrom: 20, waveTo: 58))
}

/// __Type__: a round blob (scaffolded by scripts/new-buddy.sh). Sparkles when done, sweats on errors.
struct __Type__Body: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.__id__
    private typealias P = __Type__Palette

    var body: some View {
        let s = pose.s
        ZStack {
            // Arms at rest; RaisedArms draws them raised from the spec.
            ForEach([true, false], id: \.self) { left in
                if pose.arm(left: left, spec: spec) == .rest {
                    Capsule()
                        .fill(P.bottom)
                        .overlay(Capsule().stroke(P.outline, lineWidth: 1.5 * s))
                        .unit(left ? 38 : 122, 116, 12, 22, s, rotation: left ? 20 : -20)
                }
            }

            Ellipse()
                .fill(LinearGradient(colors: [P.top, P.bottom], startPoint: .top, endPoint: .bottom))
                .overlay(Ellipse().stroke(P.outline, lineWidth: 2 * s))
                .unit(80, 94, 92, 80, s)

            BuddyFace(spec: spec, pose: pose)

            if pose.state == .finished {
                ForEach([0.0, 90], id: \.self) { angle in
                    Capsule().fill(P.sparkle).unit(40, 50, 4, 16, s, rotation: angle)
                }
            }
            if pose.state == .attention && pose.isError {
                Ellipse().fill(P.drop).unit(46, 72, 7, 10, s)
            }
        }
        .frame(width: 160 * s, height: 140 * s)
    }
}

extension BuddyIcons {
    /// __Type__'s round body with its eyes punched out.
    static func draw__Type__(_ cg: CGContext) {
        cg.addEllipse(in: CGRect(x: 2.5, y: 4, width: 13, height: 12))
        cg.fillPath()
        eyes(cg, y: 8.6, left: 6.1, right: 10)
    }
}
SWIFT
echo "Wrote $file"

# Registration. Built-in buddies: a BuddyCharacter and an entry in builtIn. Pack buddies: the pack's
# BuddyPack subclass, made here if the pack has none yet; an existing one is left for you to edit.
ok=true
if [[ -z $pack ]]; then
  list="$SOURCES/Character/BuddyCharacter.swift"
  cp "$list" "$list.bak"
  perl -0pi -e '
    s/((?:^    static let \w+ = Self\(id: .*\n)+)/$1    static let '"$id"' = Self(id: "'"$id"'", spec: .'"$id"')\n/m;
    s/(static let builtIn: \[Self\] = \[[^\]\n]*)\]/$1, .'"$id"']/;
  ' "$list"
  if grep -q "static let $id = Self(id: \"$id\", spec: .$id)" "$list" && grep -qE "static let builtIn: \[Self\] = \[.*\.$id\]" "$list"; then
    rm "$list.bak"
    echo "Registered $type in ${list#"$ROOT"/}"
  else
    mv "$list.bak" "$list"
    echo "Couldn't register $type automatically. In ${list#"$ROOT"/}, add" >&2
    echo "    static let $id = Self(id: \"$id\", spec: .$id)" >&2
    echo "and put .$id at the end of builtIn." >&2
    ok=false
  fi
else
  existing=$(grep -rlE ':[[:space:]]*BuddyPack[[:space:]]*\{' "$folder" --include='*.swift' 2>/dev/null | head -1 || true)
  if [[ -z $existing ]]; then
    words=$(printf '%s' "$pack" | tr -c 'A-Za-z0-9' ' ')
    class=""
    for word in $words; do class+="$(printf '%s' "${word:0:1}" | tr '[:lower:]' '[:upper:]')${word:1}"; done
    [[ $class == *Pack ]] || class+="Pack"
    [[ $class =~ ^[A-Za-z] ]] || class="Pack$class"
    cat > "$folder/$class.swift" <<SWIFT
/// The buddies in this pack (see Sources/ClaudeBuddy/Packs/README.md).
final class $class: BuddyPack {
    override class var buddies: [BuddyCharacter] {
        [
            .init(id: "$id", spec: .$id),
        ]
    }
}
SWIFT
    echo "Wrote $folder/$class.swift, listing $type"
  else
    echo "Add $type to the buddies in ${existing#"$ROOT"/}:" >&2
    echo "            .init(id: \"$id\", spec: .$id)," >&2
  fi
fi

cat <<EOF

Next:
  1. scripts/build.sh && build/ClaudeBuddy.app/Contents/MacOS/ClaudeBuddy --snapshot /tmp/buddy-snapshots
     and look at $type's row in buddies.png, its icon in icons.png and its tile in picker.png.
  2. Draw your buddy in ${file#"$ROOT"/}: palette, spec (name, eyes, anchors, arm), body and icon.
  3. List it in the README's buddy table (built-in buddies) or your pack's README.
EOF
$ok || exit 1
