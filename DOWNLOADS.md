# Download Location and artwork

Open YouMod → Downloading → Download Location. Choose Folder opens the native
Files folder picker. The footer shows the last selected path. Restore Default
Location clears the bookmark. Neither action migrates or deletes old files.

Files jobs snapshot the selection when they start. The library remains the source
for playback, duplicate detection, playlists and metadata. The default or custom folder gets
a second, independently managed copy, so budget for both. Name collisions get
numbered copies. Removing or renaming library items leaves exports alone.
An unavailable folder produces a warning after local completion. Re-select it
if the provider revokes the grant. Cloud synchronization after copying is up to
the provider. Photos retains its existing behavior.

## Implementation map

- Files/Settings.x, Files/YMFolder.x, Makefile and Files/Headers.h add the
  settings route, UniformTypeIdentifiers, minimal iOS bookmarks, scoped access,
  stale bookmark renewal and coordinated copy. The preference is device-local
  and outside the YouMod preference export prefix.
- Files/DownloadQueue.x uses the supplied thumbnail or YouTube HQ fallback.
  The queue itself remains session-only. Files/YMDownload.x and
  Files/Headers/YMDownloadHelpers.h fetch and normalize JPEGs alongside the
  media transfer. Artwork is best effort. Missing images do not block playback.
- Files/YMFFmpeg.x maps attached pictures for MP4/M4A and embeds JPEG attachments
  for MKV/MKA. It retries without artwork if the mux fails. Players may ignore
  artwork. Photos may change metadata.
- Files/Headers/YMArtwork.h and Files/YMLibrary.x manage local offline artwork
  named after the complete media filename plus .jpg. Library rename, replacement
  and deletion update the sidecar. Older video sidecars and generated previews
  still work. External file edits bypass this cleanup.
- .github/workflows/verify-downloads.yml builds the rootless package with the
  existing iOS 15 minimum and SDK setup. No new runtime dependencies.
  Tests/media.sh and Tests/Mux.m exercise the production mux builder with
  synthetic video and silence via desktop FFmpeg. Tests/folder.sh and
  Tests/Folder.m exercise Foundation bookmarks across processes, copy conflicts,
  invalid selections and cache isolation, rename and deletion. The macOS test
  substitutes the sandbox grant because only Files can issue the real iOS grant.

## Device verification still required

1. Note a pre-existing library item. Cancel the folder picker and verify no change.
2. Select On My iPhone. Start audio and video jobs and check queue images.
   Confirm playable exports, cover art, local playback and collision handling.
3. Repeat with iCloud Drive, force quit, reopen and download again without picking.
4. Disable networking and reopen the library. Verify cached covers. Rename and
   delete one rendition and check the other and the original item.
5. Revoke folder access. Confirm the warning and playable local file. Restore
   default, verify exports in Downloaded, and test Photos and a missing thumbnail.

New strings are English. Live YouTube playback, provider permissions and device
compatibility require a supported iOS installation with the bundled FFmpegKit.

## Default destination and picker

Files jobs now export to Documents/Downloaded by default. The directory is
created on first export. The original library stays in YouMod_Downloads.
On My iPhone uses the installed application name. To expose Documents, the
signed app must enable UIFileSharingEnabled and LSSupportsOpeningDocumentsInPlace
in its Info.plist. The tweak cannot change the installed container or grant
access to another app. Choose that folder in Files if it belongs to another app.

The full-screen picker accepts scoped grants and directly writable directories.
After a selection, check for confirmation or an inline error. A provider that
never returns a selection cannot be forced to grant access. The macOS harness
uses a temporary Documents root and tests the directly writable case.

## One-tap music

With Download Manager enabled, tap the music note on a regular video to queue
the original AAC track as an M4A in Files. The note follows PiP in the default
overlay order. Move or disable Download Music (AAC) in Manage Overlay Buttons.
The regular download arrow and last-used settings are unchanged. A paused queue
stays paused. No Opus or dubbed fallback is used. An existing M4A for that ID
is left intact, and a video alone does not prevent downloading audio.
Tests/Music.m exercises codec and track selection using synthetic format records.
On device, check the button placement, live video exclusion and duplicate notice.
