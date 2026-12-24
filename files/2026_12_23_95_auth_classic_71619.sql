-- WoW Forever client 1.60.1.71619.
-- Realm 70 stays on gamebuild 70707: list 71619 in Realm.AlsoAcceptBuilds in bnetserver.conf and worldserver.conf.
-- No auth key is known for 71619: keep Network.SkipBuildAuthKeyCheck = 1 in worldserver.conf.
-- Safe to run again. Restart bnetserver and worldserver afterwards.
DELETE FROM `build_info` WHERE `build`=71619;
INSERT INTO `build_info` (`build`,`majorVersion`,`minorVersion`,`bugfixVersion`,`hotfixVersion`) VALUES
(71619,1,60,1,NULL);
