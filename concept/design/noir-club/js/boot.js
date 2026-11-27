// Start the prototype after every screen file has registered itself.
s.provider=identity.provider;
go(location.hash.slice(1)||'home',true,false);
restorePlatformProfile();
