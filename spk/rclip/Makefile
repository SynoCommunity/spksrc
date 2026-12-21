SPK_NAME = rclip
SPK_VERS = 5.1.2
SPK_REV = 1
SPK_ICON = src/rclip.png

DEPENDS = cross/rclip

# the release binaries are built on manylinux_2_28
MIN_GLIBC_VERSION = 2.28
REQUIRED_MIN_DSM = 7.2

MAINTAINER = yurijmikhalevich
DESCRIPTION = "Search photos by text or by a similar image from the terminal, using an AI model that runs on your NAS. Run rclip over SSH in a folder of photos, followed by what to look for, such as an orange cat. rclip keeps its model and indexes in your home folder, so turn on the User Home service or set RCLIP_DATADIR."
DISPLAY_NAME = rclip
CHANGELOG = "Initial package release."
STARTABLE = no

HOMEPAGE = https://github.com/yurijmikhalevich/rclip
SUPPORTURL = https://github.com/yurijmikhalevich/rclip/discussions/new/choose

LICENSE = MIT

SPK_COMMANDS = bin/rclip

include ../../mk/spksrc.spk.mk
