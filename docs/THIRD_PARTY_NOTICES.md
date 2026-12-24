# Third-party notices

## PixelMusic

The Music screens in `app/lib/music/` (the library header and tabs, song
rows, album and artist cards, the mini player, the full player and its seek
bar, the Home tab, playlist cards, the lyrics sheet, and the type and colour
setup) are a Flutter port of the design of
[PixelMusic](https://github.com/ianshulyadav/PixelMusic), which is licensed
under the GNU General Public License v3.0.

Those files are therefore covered by the GPL-3.0, and builds of this app
that include them are distributed under the GPL-3.0 as a whole. The rest of
the source keeps its MIT license, which the GPL permits combining with. The
full GPL text is at <https://www.gnu.org/licenses/gpl-3.0.txt>.

## Fonts

Google Sans Flex (`app/assets/fonts/GoogleSansFlex-Variable.ttf`) is used
under the SIL Open Font License 1.1; see
`app/assets/fonts/GoogleSansFlex-OFL.txt`.

## Data

Album names, years and covers come from MusicBrainz and the Cover Art
Archive.
 Lyrics come from LRCLIB. Playlist import reads the public
page of a Spotify or YouTube playlist to learn its song names; nothing is
played or downloaded from either service.
