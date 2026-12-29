# ADR-010 Media library from channels and groups

Status. Accepted 2026-12-23 for personal use among friends. Terms items open.

## Decision

A Telegram vault gets a Media tab. The user picks joined channels or groups and
tags each as movies or TV. Orbit reads their history, matches video filenames
against TMDB and streams files through the loopback server without storing
them in the vault. Code lives in `app/lib/media/`.

## What changes for privacy

- Cleaned titles parsed from filenames or captions are sent to
  api.themoviedb.org. Artwork loads from image.tmdb.org. Vault files and their
  names are never sent.
- The user supplies their own TMDB key, kept in the encrypted settings table.
  A build may pass `--dart-define=TMDB_TOKEN=...`; do not commit one.
- No analytics or hosted backend is added.

## Storage

The library is one JSON value in the settings table. It is a cache that a
refresh rebuilds, so it is not part of the metadata log and needs no schema
change.

## Open items

- Official sponsored messages are not implemented. Clause 3.3 of the Telegram
  API terms requires them in apps that give access to channel content. This
  widens the risk recorded in ADR-005. Do not publish builds with the Media tab
  until this is done.
- TMDB requires its logo next to the attribution notice. Only the notice is
  shown.
- TMDB use is limited to non-commercial purposes without a license.
- Streaming channel files has not been checked against live Telegram.
- Offline saving is not built. A match can be fixed by hand.
- Public channels are read by username without joining them. Watched marks
  stay on the device, in the same settings entry as the library.
- Playing a matched title sends its IMDb id, season and episode to IntroDB
  for skip times. Looking for subtitles sends the same to the OpenSubtitles
  v3 Stremio addon, whose terms of use for other apps are not published.
- Simkl sync is optional. The person registers their own Simkl app and
  enters its client ID; sign-in is the OAuth device flow, so no secret ships.
  Tokens live in the encrypted settings table. Watched marks are queued and
  sent to Simkl; marks made elsewhere are read behind the activities check.
- Trakt sync works the same way as Simkl. Trakt's device flow may ask for
  the app's client secret, so the person can enter their own; it is stored
  with the tokens in the encrypted settings table and never ships in the app.
- MDBList is connected with the person's own API key, as its usage rules
  ask for apps without a backend. It syncs watched marks like the other two
  and adds outside ratings to title pages, fetched when a page is opened.
- Music is a second library in its own settings entry, read from channels
  the person picks for it. Artist and title come from Telegram's audio tags
  or the file name. Album, year and cover come from MusicBrainz and the Cover
  Art Archive, asked once a song at one request a second, which sends each
  song's artist and title to MusicBrainz. Songs play in `OrbitMusicService`,
  a media session service that holds one song at a time; the queue stays on
  the Flutter side, so it stops when the app is swiped away. Not checked on
  a device or against live MusicBrainz.
  Each song's own tags (ID3v2, FLAC, MP4, Ogg) are read first, fetching only
  the part of the file that holds them; they name the title, artist and
  album, and the embedded cover is saved under the app's private
  `music_art` directory, unencrypted. MusicBrainz is asked only about songs
  whose file names no album. Playlists, play counts and the play history
  live in the same settings entry and feed the Home tab. Lyrics come from
  LRCLIB by artist and title. A Spotify or YouTube playlist link is imported
  by reading its public page and matching the song names against the
  library; neither service is played from.
  A YouTube Music account can be signed in to on Google's own page in a
  web view (`YtMusicLoginActivity`); only the YouTube cookies are kept, in
  the encrypted settings, and the web view's cookie store is wiped on
  close. They are used to read the account's playlists and liked songs
  through YouTube Music's private web interface, which YouTube does not
  offer to other apps and may change or refuse. Nothing is written to the
  account. Verified against a public playlist only, not a signed-in one.
  A synced playlist's songs that the library lacks are kept as YouTube
  songs and streamed: each time one starts, YouTube's player interface is
  asked (as its visionOS client, then Android VR, with a minted visitor
  and without the account; the order and values follow the Flow project) for the audio
  address, which the playback service accepts only on `*.googlevideo.com`
  over HTTPS. This is outside YouTube's terms, could not be exercised from
  the build machine, and stops working whenever YouTube changes it. Song
  tags are read eight files at a time, behind the transfers' foreground
  service so the reading goes on after the app leaves the screen; the
  screens are told at most every 800 ms and the sorted lists are cached.
  A search of the songs also asks YouTube Music's search (songs only, no
  account), and "Start radio" plays the queue its `next` interface builds
  around a song. Both parsers were checked against live answers.

## Look of the Movies and TV screens

The Media home, the title page and the screens opened from them use the
same PixelMusic-derived theme as Music (`MediaTheme` wraps `MusicTheme`):
a tinted header with pill tabs over a rounded sheet, large pill actions,
and on a title page a colour scheme worked out from its TMDB poster. The
watchlist is kept locally in the library setting; it is not sent to
Simkl, Trakt or MDBList.

## Live TV

Live TV lists channels from sources the user adds: the link to an add-on
manifest (the Stremio add-on protocol: `catalog` and `stream` answers
under the manifest's address), or an M3U playlist or JSON channel list by
link or from a file. No source ships with the app, and the app does not
check what a source carries; that is the choice of whoever adds it.

The native player still opens loopback addresses only. A live stream is
played through `LiveProxy`, a relay bound to 127.0.0.1 that fetches the
stream with the headers its source asks for and rewrites the addresses
inside HLS playlists to point back at itself. Each stream gets a random
token in its address, so another app on the device cannot use the relay,
and the token stops working when the player closes.


## Add-on streams, calendar and downloads

Ported in idea from Nuvio (GPL-3), written fresh in Dart.

- An add-on whose manifest finds streams for `movie` or `series` is kept
  as a source even when it has no live channels. A title page asks every
  such add-on with the title's IMDb id (`tt…`, or `tt…:season:episode`)
  and lists the answers. Only plain web addresses are offered; torrents
  are counted and named as left out. No add-on is bundled.
- Add-on playback goes through the same loopback relay as Live TV and
  keeps its place under `addon:<title>[:sNeM]`, the same id a download
  of it uses.
- The calendar asks TMDB for the last and next episode of each show in
  the library or on the watchlist, and the release day of watchlist
  movies; it is kept in memory for six hours.
- Downloads fetch a stream that is a single file into the app's own
  storage, one at a time, resuming with a range request. HLS playlists
  are refused. Finished files are served to the player by the relay.
- Discover lists the `movie` and `series` catalogs of the add-ons. A
  title is matched to TMDB by its IMDb id, a `tmdb:` id, or its name,
  and then opens the ordinary title page.
- A title started from an add-on is remembered by its playback id and
  offered in Continue watching; playing it asks the add-ons again.
- Streams are listed best picture first by what their names say
  (2160p … 480p); this and playing the first one unasked are options.
- Collections are rows the user adds to the Media page: a TMDB film
  series, studio, genre or public list, or an add-on's list.
- Profiles each have their own watched marks, watchlist and add-on
  plays, kept inside the library setting; the top level stays the main
  profile so older data reads unchanged. A PIN is stored as a hash.
  Playback positions and the linked sync accounts are not per profile:
  sync runs for the main profile only.

## Player options

The video player gains choices kept in the settings table under
`viewer.playerOptions`: whether the next episode plays by itself and after how
many seconds, whether timed intros and recaps are jumped without asking, the
first audio language, a subtitle language to turn on by itself, and how far
ahead to load. Languages and loading are handed to the native player when it is
created, so they apply from the next video.

The sound can be moved against the picture for one video. The native player
puts an audio processor in front of the sink which leads with silence (sound
later) or drops the first of the sound (sound earlier) each time the sound
restarts; changing the delay seeks to the current position so it takes effect.
It works on decoded 16-bit and float sound only.

Subtitles gain a text colour and a choice of background, kept with size and
height. With subtitles from outside the file, "Sync to a line" lists the lines
around the current moment; the one picked is taken to be spoken now, which sets
the delay.

## Media servers and debrid

Media can browse Jellyfin, Emby and Plex servers the user signs in to. Jellyfin
and Emby take a name and password once (`/Users/AuthenticateByName`); only the
server's access token is kept. Plex takes the server address and an
X-Plex-Token. Addresses and tokens live in the encrypted settings table under
`media.servers` and are sent to that server only. Libraries, titles and
episodes are listed from the server; a file is played as it is on the server
(no transcoding is asked for) through the same loopback relay add-on streams
use. Server titles are not merged into the library, watch marks or sync.

A debrid account (Real-Debrid or Premiumize) turns the torrent offers of the
user's add-ons into direct links. The API key is kept under `media.debrid` in
the encrypted settings table and sent to that service only. A torrent the
service does not already hold ready is refused, and on Real-Debrid it is
removed from the account again, so nothing is left downloading unasked. Orbit
still has no torrent engine of its own.

## Watch party, new episodes and home layout

A watch party runs through a Telegram group the user is already in; Orbit has
no server of its own. The host's player posts one text message in the group
and edits it when playback changes (at most every three seconds) and every
twenty seconds otherwise. The message names the Telegram message that holds
the video, the position, whether it plays, and the host's clock. Guests read
it, open the same video from their own library and keep within about two and a
half seconds of it. Only the host steers. The phones' clocks are trusted, so a
phone whose clock is off is off by as much. Leaving marks the message ended.

New-episode notifications are posted when Media is opened, for episodes of the
user's shows that aired in the last two days. Orbit does not wake in the
background for them. Each episode is told about once.

The Media home can hide any of its rows and draw posters in three sizes
(`media.homelayout`). Colours stay Orbit's own.

## Torrent and Usenet playback (0.58.0)

Both end in the same place: a `RangeSource` served on 127.0.0.1 behind a
random token (`range_server.dart`), so the native player and its
loopback-only guard are unchanged.

- **Torrents** (`torrent_play.dart`, `TorrentEngine.kt`): libtorrent4j
  fetches the chosen file in playing order into the app cache. Dart asks
  the engine to `ensure` a byte range before reading it from disk. Files
  are deleted when playback stops. Off by default, because peers see the
  device's address; a debrid account is still tried first when set.
- **Usenet** (`usenet_engine.dart`, `usenet.dart`): written in Dart. A
  Newznab indexer finds releases; the NZB's articles are fetched over
  NNTP, yEnc decoded and served by range. Videos posted as they are and
  videos stored uncompressed in RAR4/RAR5 volumes play; compressed or
  password-locked archives are refused with a clear message.

The provider password and indexer key live only in the encrypted settings
table. No indexer, provider or tracker is bundled.

## Storage (0.60)

A person can connect their own storage beside Telegram's channels: an SMB
share, WebDAV (which Alist and Nextcloud speak), a Synology NAS, Dropbox,
OneDrive or Google Drive. A folder of a storage is added as Movies, Series
or Music and then behaves as a channel does: `CombinedSource` sends channel
ids at or above `storageChatBase` to `MediaStorage` and everything else to
Telegram. Files are read in ranges and handed to the player through the
loopback range server, so nothing is downloaded first.

- Addresses, passwords and tokens are kept only in the encrypted settings
  table and sent only to the storage they belong to. Access is read-only.
- Cloud sign-in uses each service's public-client flow (Google: loopback
  redirect with PKCE; OneDrive: device code; Dropbox: PKCE with a pasted
  code). No sign-in key is bundled; a person enters their own once.
- SMB goes through smbj on the Android side; the others are plain HTTPS
  written in Dart.
