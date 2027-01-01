# The two sites of BluffCards on the host, one place for every tool (dot-sourced).
# dev     = test server: dev panel in the build, BC_DEV=1, any version at any moment.
# release = players: build without the dev panel, its own server, database and keys.
function Get-HostSite([string]$name) {
	switch ($name) {
		"dev" {
			return @{
				Name = "dev"; Url = "https://dev.bluffcards.duckdns.org"; Remote = "/opt/bluffcards"; Preset = "Web Dev"
				Stack = "bluffcards"; ConsolePort = 7361; TunnelPort = 7371
			}
		}
		"release" {
			return @{
				Name = "release"; Url = "https://bluffcards.duckdns.org"; Remote = "/opt/bluffcards-release"; Preset = "Web"
				Stack = "bluffcards-release"; ConsolePort = 7381; TunnelPort = 7391
			}
		}
	}
	throw "unknown site: $name (dev | release)"
}
