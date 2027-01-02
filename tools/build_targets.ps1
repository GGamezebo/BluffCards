# Platforms BluffCards is built for, one place for every tool (dot-sourced). The preset marks the build with the
# feature of its store, the HFSM opens the branch of that feature (src/game/contexts/platform).
# Store   = players get it: it must look for the release server.
# Budget  = largest first load of a web build (gzip) or largest package, MB; 0 = not checked.
# Brotli  = copies of the engine and the game packed here (precompress.py): the store may pack them worse or not at all.
# Zip     = the store takes an archive with index.html in its root.
# Needs   = what has to be on this computer before the build; checked by build.ps1.
$BuildTargets = [ordered]@{
	"site"        = @{ Preset = "Web"; File = "index.html"; Store = $true; Budget = 15 }
	"itch"        = @{ Preset = "Web Itch"; File = "index.html"; Store = $true; Budget = 15; Brotli = $true; Zip = $true }
	"yandex"      = @{ Preset = "Web Yandex"; File = "index.html"; Store = $true; Budget = 15; Brotli = $true; Zip = $true }
	"vk"          = @{ Preset = "Web VK"; File = "index.html"; Store = $true; Budget = 15; Brotli = $true; Zip = $true }
	"telegram"    = @{ Preset = "Web Telegram"; File = "index.html"; Store = $true; Budget = 15 }
	"android"     = @{ Preset = "Android"; File = "BluffCards.apk"; Needs = @("debug key") }
	"google_play" = @{ Preset = "Android Google Play"; File = "BluffCards.aab"; Store = $true; Needs = @("release key", "gradle template") }
	"rustore"     = @{ Preset = "Android RuStore"; File = "BluffCards.apk"; Store = $true; Needs = @("release key") }
	"ios"         = @{ Preset = "iOS"; File = "BluffCards.ipa"; Store = $true; Needs = @("apple team") }
	"windows"     = @{ Preset = "Windows Desktop"; File = "BluffCards.exe" }
	"steam"       = @{ Preset = "Windows Steam"; File = "BluffCards.exe"; Store = $true }
}
