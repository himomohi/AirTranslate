"""Regenerate FinderLayout.bin with ds-store 1.3.4 and mac-alias 2.2.4.
The release build copies the finished layout and requires neither package.
"""
from datetime import datetime, timezone
from pathlib import Path

from ds_store import DSStore
from mac_alias import Alias, TargetInfo, VolumeInfo

# Use a path on the destination volume, never a build machine inode or home path.
epoch = datetime(1904, 1, 1, tzinfo=timezone.utc)
volume = VolumeInfo("AirTranslate", epoch, b"H+", 5, 0, b"\0\0",
                    posix_path="/Volumes/AirTranslate")
target = TargetInfo(0, "AirTranslate.tiff", 0xffffffff, 0xffffffff, epoch,
                    b"\0" * 4, b"\0" * 4, folder_name=".background",
                    carbon_path="AirTranslate:.background:AirTranslate.tiff",
                    posix_path="/.background/AirTranslate.tiff")
alias = Alias(volume=volume, target=target).to_bytes()
layout = Path("FinderLayout.bin")
with DSStore.open(str(layout), "w+") as store:
    store["."]["bwsp"] = dict(WindowBounds="{{180, 160}, {720, 400}}",
                              ShowStatusBar=False, ShowToolbar=False, ShowSidebar=False,
                              ShowTabView=False, ShowPathbar=False, ContainerShowSidebar=False,
                              PreviewPaneVisibility=False, SidebarWidth=0)
    store["."]["icvl"] = (b"type", b"icnv")
    store["."]["icvp"] = dict(viewOptionsVersion=1, backgroundType=2, backgroundImageAlias=alias,
                              backgroundColorRed=1.0, backgroundColorGreen=1.0, backgroundColorBlue=1.0,
                              gridOffsetX=0.0, gridOffsetY=0.0, gridSpacing=100.0, arrangeBy="none",
                              showIconPreview=True, showItemInfo=False, labelOnBottom=True,
                              textSize=15.0, iconSize=112.0, scrollPositionX=0.0, scrollPositionY=0.0)
    store["AirTranslate.app"]["Iloc"] = (154, 190)
    store["Applications"]["Iloc"] = (566, 190)

with DSStore.open(str(layout), "r") as store:
    assert store["AirTranslate.app"]["Iloc"] == (154, 190)
    assert store["Applications"]["Iloc"] == (566, 190)
    assert store["."]["icvp"]["backgroundImageAlias"] == alias
