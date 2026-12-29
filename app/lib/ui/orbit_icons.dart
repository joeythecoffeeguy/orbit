import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'tokens.dart';

/// Orbit's rounded line glyphs. One visual family for viewer chrome, menus,
/// and primary navigation so controls stay thin and calm over media.
enum OrbitGlyph {
  back,
  chevronLeft,
  chevronRight,
  chevronUp,
  chevronDown,
  more,
  moreHorizontal,
  menu,
  add,
  close,
  check,
  checkCircle,
  circle,
  heart,
  star,
  bookmark,
  rotate,
  loop,
  details,
  visibilityOff,
  scan,
  sliders,
  filter,
  sort,
  dragHandle,
  share,
  trash,
  edit,
  restore,
  download,
  upload,
  openInNew,
  history,
  image,
  movie,
  document,
  file,
  folder,
  folderPlus,
  tag,
  storage,
  grid,
  list,
  fit,
  lock,
  lockOpen,
  key,
  fingerprint,
  shield,
  shieldCheck,
  musicNote,
  radioSelected,
  radioUnselected,
  videoOff,
  play,
  pause,
  replay,
  replay10,
  forward10,
  fastForward,
  brightness,
  contrast,
  moon,
  volume,
  volumeOff,
  subtitles,
  headphones,
  stopCircle,
  pip,
  fullscreen,
  fullscreenExit,
  speed,
  portrait,
  landscape,
  search,
  searchOff,
  library,
  recent,
  settings,
  move,
  copy,
  info,
  archive,
  unarchive,
  cloud,
  cloudCheck,
  wifi,
  battery,
  palette,
  code,
  balance,
  swapVert,
  priority,
  alert,
  warning,
  pieChart,
  textDecrease,
  textIncrease,
  textSize,
  send,
  phone,
  globe,
}

const String _svgOpen =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
    'fill="none" stroke="#FFFFFF" stroke-width="1.85" '
    'stroke-linecap="round" stroke-linejoin="round">';
const String _svgClose = '</svg>';
const String _whiteFill = 'fill="#FFFFFF" stroke="none"';
const String _whiteEvenOdd = 'fill="#FFFFFF" fill-rule="evenodd" stroke="none"';

String _body(OrbitGlyph glyph, {bool filled = false}) => switch (glyph) {
      OrbitGlyph.back => '<path d="M14.5 5.5 8 12l6.5 6.5"/>',
      OrbitGlyph.chevronLeft => '<path d="m14 6-6 6 6 6"/>',
      OrbitGlyph.chevronRight => '<path d="m10 6 6 6-6 6"/>',
      OrbitGlyph.chevronUp => '<path d="m6 14 6-6 6 6"/>',
      OrbitGlyph.chevronDown => '<path d="m6 10 6 6 6-6"/>',
      OrbitGlyph.more => '<circle cx="12" cy="5.5" r="1.45" $_whiteFill/>'
          '<circle cx="12" cy="12" r="1.45" $_whiteFill/>'
          '<circle cx="12" cy="18.5" r="1.45" $_whiteFill/>',
      OrbitGlyph.moreHorizontal =>
        '<circle cx="5.5" cy="12" r="1.45" $_whiteFill/>'
            '<circle cx="12" cy="12" r="1.45" $_whiteFill/>'
            '<circle cx="18.5" cy="12" r="1.45" $_whiteFill/>',
      OrbitGlyph.menu => '<path d="M4 7h16M4 12h16M4 17h16"/>',
      OrbitGlyph.add => '<path d="M12 5v14M5 12h14"/>',
      OrbitGlyph.heart => filled
          ? '<path d="M12 20.3S4.5 15.7 4.5 9.8A3.9 3.9 0 0 1 12 7.6a3.9 3.9 0 0 1 7.5 2.2c0 5.9-7.5 10.5-7.5 10.5Z" $_whiteFill/>'
          : '<path d="M12 20.3S4.5 15.7 4.5 9.8A3.9 3.9 0 0 1 12 7.6a3.9 3.9 0 0 1 7.5 2.2c0 5.9-7.5 10.5-7.5 10.5Z"/>',
      OrbitGlyph.star => filled
          ? '<path d="M12 3.8l2.5 5.1 5.6.8-4 4 .9 5.5-5-2.7-5 2.7.9-5.5-4-4 5.6-.8L12 3.8Z" $_whiteFill/>'
          : '<path d="M12 3.8l2.5 5.1 5.6.8-4 4 .9 5.5-5-2.7-5 2.7.9-5.5-4-4 5.6-.8L12 3.8Z"/>',
      OrbitGlyph.bookmark => filled
          ? '<path d="M6.5 3.6h11a1.4 1.4 0 0 1 1.4 1.4v15.4a.5.5 0 0 1-.76.43L12 17.05l-6.14 3.78a.5.5 0 0 1-.76-.43V5a1.4 1.4 0 0 1 1.4-1.4Z" $_whiteFill/>'
          : '<path d="M6.5 4h11a1 1 0 0 1 1 1v15l-6.5-4L5.5 20V5a1 1 0 0 1 1-1Z"/>',
      OrbitGlyph.rotate =>
        '<path d="M20 12a8 8 0 1 1-2.34-5.66L20 8.5M20 4v4.5h-4.5"/>',
      OrbitGlyph.loop =>
        '<path d="M17 3.5 20 6.5l-3 3M4.5 11V9.5a3 3 0 0 1 3-3H20M7 20.5l-3-3 3-3M19.5 13v1.5a3 3 0 0 1-3 3H4"/>',
      OrbitGlyph.details =>
        '<path d="M2.8 12s3.3-5.8 9.2-5.8S21.2 12 21.2 12s-3.3 5.8-9.2 5.8S2.8 12 2.8 12Z"/>'
            '<circle cx="12" cy="12" r="2.7"/>',
      OrbitGlyph.visibilityOff =>
        '<path d="M4 4.5l16 15M10.2 6.5A9.6 9.6 0 0 1 12 6.2c5.9 0 9.2 5.8 9.2 5.8a16 16 0 0 1-2.7 3.5M6.6 8.2A15.7 15.7 0 0 0 2.8 12s3.3 5.8 9.2 5.8c1.2 0 2.3-.2 3.3-.6M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
      OrbitGlyph.scan =>
        '<path d="M4 8.5v-3A1.5 1.5 0 0 1 5.5 4h3M15.5 4h3A1.5 1.5 0 0 1 20 5.5v3M20 15.5v3a1.5 1.5 0 0 1-1.5 1.5h-3M8.5 20h-3A1.5 1.5 0 0 1 4 18.5v-3M8 12h8"/>',
      OrbitGlyph.sliders =>
        '<path d="M4 7h9.5M18.5 7H20M4 12h3.5M12.5 12H20M4 17h7.5M16.5 17H20"/>'
            '<circle cx="16" cy="7" r="2"/>'
            '<circle cx="10" cy="12" r="2"/>'
            '<circle cx="14" cy="17" r="2"/>',
      OrbitGlyph.filter => '<path d="M4 7h16M7 12h10M10 17h4"/>',
      OrbitGlyph.sort =>
        '<path d="M4 7h9M4 12h6M4 17h3M17 5v14M13.8 15.8 17 19l3.2-3.2"/>',
      OrbitGlyph.dragHandle => '<circle cx="9" cy="8" r="1.3" $_whiteFill/>'
          '<circle cx="15" cy="8" r="1.3" $_whiteFill/>'
          '<circle cx="9" cy="12" r="1.3" $_whiteFill/>'
          '<circle cx="15" cy="12" r="1.3" $_whiteFill/>'
          '<circle cx="9" cy="16" r="1.3" $_whiteFill/>'
          '<circle cx="15" cy="16" r="1.3" $_whiteFill/>',
      OrbitGlyph.share => '<circle cx="6" cy="12" r="2.4"/>'
          '<circle cx="17.5" cy="5.5" r="2.4"/>'
          '<circle cx="17.5" cy="18.5" r="2.4"/>'
          '<path d="m8.1 10.9 7.4-4.4M8.1 13.1l7.4 4.4"/>',
      OrbitGlyph.trash =>
        '<path d="M4 7h16M9.5 7V4.8h5V7M6.5 7l.8 11.7a1.5 1.5 0 0 0 1.5 1.3h6.4a1.5 1.5 0 0 0 1.5-1.3L18.5 7M10 10.5v5M14 10.5v5"/>',
      OrbitGlyph.edit =>
        '<path d="m4.5 19.5.9-3.8L15.7 5.4a2 2 0 0 1 2.8 0l.1.1a2 2 0 0 1 0 2.8L8.3 18.6l-3.8.9ZM13.9 7.2l2.9 2.9"/>',
      OrbitGlyph.restore =>
        '<path d="M4 12a8 8 0 1 0 2.3-5.6L4 8.5M4 4.5v4h4"/>',
      OrbitGlyph.download =>
        '<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5M5 19.5h14"/>',
      OrbitGlyph.upload =>
        '<path d="M12 16V5M7.5 9.5 12 5l4.5 4.5M5 19.5h14"/>',
      OrbitGlyph.openInNew =>
        '<path d="M11 5H6.5A1.5 1.5 0 0 0 5 6.5v11A1.5 1.5 0 0 0 6.5 19h11a1.5 1.5 0 0 0 1.5-1.5V13M14 4h6v6M20 4l-9 9"/>',
      OrbitGlyph.history =>
        '<path d="M4 12a8 8 0 1 0 2.3-5.6L4 8.5M4 4.5v4h4M12 8v4.3l2.8 2"/>',
      OrbitGlyph.image => filled
          ? '<path d="M6.5 4.5h11a3 3 0 0 1 3 3v9a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3v-9a3 3 0 0 1 3-3Z'
              'M7.15 9.1a1.55 1.55 0 1 0 3.1 0a1.55 1.55 0 1 0-3.1 0Z'
              'M5.9 16.7l3.7-4.1a1 1 0 0 1 1.5 0l1.9 2.1 1.6-1.7a1 1 0 0 1 1.5 0l2.1 2.3a.85.85 0 0 1-.63 1.42H6.53a.85.85 0 0 1-.63-1.42Z" $_whiteEvenOdd/>'
          : '<rect x="3.5" y="4.5" width="17" height="15" rx="3"/>'
              '<circle cx="8.7" cy="9.4" r="1.5"/>'
              '<path d="m4.5 17 4.7-4.4a1.4 1.4 0 0 1 1.9 0l2 1.9 1.6-1.5a1.4 1.4 0 0 1 1.9 0l3.2 3"/>',
      OrbitGlyph.movie => filled
          ? '<rect x="3.2" y="5.5" width="12.2" height="13" rx="2.4" $_whiteFill/>'
              '<path d="M16.4 9.7 20.6 7a.6.6 0 0 1 .9.5v9a.6.6 0 0 1-.9.5l-4.2-2.7V9.7Z" $_whiteFill/>'
          : '<path d="M4 7.5A1.5 1.5 0 0 1 5.5 6h8A1.5 1.5 0 0 1 15 7.5v9a1.5 1.5 0 0 1-1.5 1.5h-8A1.5 1.5 0 0 1 4 16.5v-9ZM15 10.5l5-3v9l-5-3"/>',
      OrbitGlyph.document => filled
          ? '<path d="M6.5 3.5h5.8v4a2 2 0 0 0 2 2h4.2V19a1.8 1.8 0 0 1-1.8 1.8H6.5A1.8 1.8 0 0 1 4.7 19V5.3a1.8 1.8 0 0 1 1.8-1.8Z'
              'M8 12.6a.8.8 0 0 1 .8-.8h6.4a.8.8 0 0 1 0 1.6H8.8a.8.8 0 0 1-.8-.8Z'
              'M8 16.1a.8.8 0 0 1 .8-.8h4.2a.8.8 0 0 1 0 1.6H8.8a.8.8 0 0 1-.8-.8Z" $_whiteEvenOdd/>'
              '<path d="M13.9 3.7 18.3 8.1h-3.6a.8.8 0 0 1-.8-.8V3.7Z" $_whiteFill/>'
          : '<path d="M6.5 3.5h7L18 8v11a1.5 1.5 0 0 1-1.5 1.5h-10A1.5 1.5 0 0 1 5 19V5a1.5 1.5 0 0 1 1.5-1.5Z"/>'
              '<path d="M13.5 3.5V8H18M8.5 12h7M8.5 15.5h5"/>',
      OrbitGlyph.file => filled
          ? '<path d="M6.5 3.5h5.8v4a2 2 0 0 0 2 2h4.2V19a1.8 1.8 0 0 1-1.8 1.8H6.5A1.8 1.8 0 0 1 4.7 19V5.3a1.8 1.8 0 0 1 1.8-1.8Z" $_whiteFill/>'
              '<path d="M13.9 3.7 18.3 8.1h-3.6a.8.8 0 0 1-.8-.8V3.7Z" $_whiteFill/>'
          : '<path d="M6.5 3.5h7L18 8v11a1.5 1.5 0 0 1-1.5 1.5h-10A1.5 1.5 0 0 1 5 19V5a1.5 1.5 0 0 1 1.5-1.5Z"/>'
              '<path d="M13.5 3.5V8H18"/>',
      OrbitGlyph.folderPlus =>
        '<path d="M3.5 7.5A1.5 1.5 0 0 1 5 6h4l2 2.2h8a1.5 1.5 0 0 1 1.5 1.5v8.8a1.5 1.5 0 0 1-1.5 1.5H5a1.5 1.5 0 0 1-1.5-1.5v-11ZM12 11v5M9.5 13.5h5"/>',
      OrbitGlyph.tag =>
        '<path d="M11.8 4.2H19a1 1 0 0 1 1 1v7.2a1.5 1.5 0 0 1-.44 1.06l-6.9 6.9a1.5 1.5 0 0 1-2.12 0l-6.2-6.2a1.5 1.5 0 0 1 0-2.12l6.9-6.9a1.5 1.5 0 0 1 1.06-.44Z"/>'
            '<circle cx="16" cy="8" r="1.2"/>',
      OrbitGlyph.storage => '<rect x="4" y="4.5" width="16" height="6" rx="2"/>'
          '<rect x="4" y="13.5" width="16" height="6" rx="2"/>'
          '<circle cx="7.5" cy="7.5" r=".9" $_whiteFill/>'
          '<circle cx="7.5" cy="16.5" r=".9" $_whiteFill/>',
      OrbitGlyph.grid => '<rect x="4" y="4" width="6.5" height="6.5" rx="1.6"/>'
          '<rect x="13.5" y="4" width="6.5" height="6.5" rx="1.6"/>'
          '<rect x="4" y="13.5" width="6.5" height="6.5" rx="1.6"/>'
          '<rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.6"/>',
      OrbitGlyph.list => '<path d="M8 6.5h12M8 12h12M8 17.5h12"/>'
          '<circle cx="4" cy="6.5" r="1" $_whiteFill/>'
          '<circle cx="4" cy="12" r="1" $_whiteFill/>'
          '<circle cx="4" cy="17.5" r="1" $_whiteFill/>',
      OrbitGlyph.lock => filled
          ? '<path d="M8 10.5V8a4 4 0 0 1 8 0v2.5"/>'
              '<path d="M7.3 10.2h9.4a2.5 2.5 0 0 1 2.5 2.5v5.6a2.5 2.5 0 0 1-2.5 2.5H7.3a2.5 2.5 0 0 1-2.5-2.5v-5.6a2.5 2.5 0 0 1 2.5-2.5Z'
              'M10.6 14.3a1.4 1.4 0 1 1 2.8 0 1.4 1.4 0 0 1-.55 1.11v1.44a.85.85 0 0 1-1.7 0v-1.44a1.4 1.4 0 0 1-.55-1.11Z" $_whiteEvenOdd/>'
          : '<rect x="5" y="10.5" width="14" height="10" rx="2.2"/>'
              '<path d="M8 10.5V8a4 4 0 0 1 8 0v2.5M12 14.5v2"/>',
      OrbitGlyph.lockOpen =>
        '<rect x="5" y="10.5" width="14" height="10" rx="2.2"/>'
            '<path d="M8 10.5V8a4 4 0 0 1 7.4-2.1M12 14.5v2"/>',
      OrbitGlyph.musicNote => filled
          ? '<path d="M19.8 4.4a1.1 1.1 0 0 0-1.3-.9l-9.2 2A1.1 1.1 0 0 0 8.4 6.6v8.2a3.3 3.3 0 1 0 2.1 3.1V9.3l7.2-1.6v5a3.3 3.3 0 1 0 2.1 3.1V4.4Z" $_whiteFill/>'
          : '<path d="M9 17.5V6.2L19 4v11.3M9 17.5a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0ZM19 15.3a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0Z"/>',
      OrbitGlyph.radioSelected => '<circle cx="12" cy="12" r="8.5"/>'
          '<circle cx="12" cy="12" r="3.8" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.radioUnselected => '<circle cx="12" cy="12" r="8.5"/>',
      OrbitGlyph.videoOff => '<path d="M10 7v10l8-5-8-5Z"/>'
          '<path d="M4 4.5l15.5 15.5"/>',
      OrbitGlyph.fit =>
        '<path d="M9 4H5.5A1.5 1.5 0 0 0 4 5.5V9M15 4h3.5A1.5 1.5 0 0 1 20 5.5V9M20 15v3.5a1.5 1.5 0 0 1-1.5 1.5H15M9 20H5.5A1.5 1.5 0 0 1 4 18.5V15M12 10v4M10 12h4"/>',
      OrbitGlyph.play =>
        '<path d="M8 5.2v13.6a.5.5 0 0 0 .76.43l10.6-6.8a.5.5 0 0 0 0-.86L8.76 4.77A.5.5 0 0 0 8 5.2Z" fill="#FFFFFF"/>',
      OrbitGlyph.pause =>
        '<rect x="7" y="5" width="3.6" height="14" rx="1.3" fill="#FFFFFF"/>'
            '<rect x="13.4" y="5" width="3.6" height="14" rx="1.3" fill="#FFFFFF"/>',
      OrbitGlyph.replay =>
        '<path d="M19.2 8.2A8 8 0 1 0 20 12"/><path d="M19.5 4.5v4.2h-4.2"/>'
            '<path d="M10 9.4v5.2l4.3-2.6L10 9.4Z" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.replay10 =>
        '<path d="M5 12a7 7 0 1 0 1.7-4.6L5 9.2M5 5.2v4h4"/>'
            '<path d="M9.4 10v4M13 10.2h2.4v3.6H13z"/>',
      OrbitGlyph.forward10 =>
        '<path d="M19 12a7 7 0 1 1-1.7-4.6L19 9.2M19 5.2v4h-4"/>'
            '<path d="M9.4 10v4M13 10.2h2.4v3.6H13z"/>',
      OrbitGlyph.fastForward =>
        '<path d="M4 6.5v11l7.5-5.5L4 6.5ZM12.5 6.5v11l7.5-5.5-7.5-5.5Z" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.brightness => '<circle cx="12" cy="12" r="3.6"/>'
          '<path d="M12 3.5v2M12 18.5v2M3.5 12h2M18.5 12h2M6 6l1.4 1.4M16.6 16.6 18 18M18 6l-1.4 1.4M7.4 16.6 6 18"/>',
      OrbitGlyph.contrast => '<circle cx="12" cy="12" r="8.5"/>'
          '<path d="M12 3.5a8.5 8.5 0 0 1 0 17Z" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.moon =>
        '<path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5Z"/>',
      OrbitGlyph.volume =>
        '<path d="M4 9.5h3.2L12 5.8v12.4l-4.8-3.7H4a1 1 0 0 1-1-1v-3a1 1 0 0 1 1-1ZM15 9a4.2 4.2 0 0 1 0 6M17.6 6.5a8 8 0 0 1 0 11"/>',
      OrbitGlyph.volumeOff =>
        '<path d="M4 9.5h3.2L12 5.8v12.4l-4.8-3.7H4a1 1 0 0 1-1-1v-3a1 1 0 0 1 1-1ZM16 9.5l4.5 5M20.5 9.5l-4.5 5"/>',
      OrbitGlyph.subtitles =>
        '<rect x="3.5" y="5.5" width="17" height="13" rx="3"/>'
            '<path d="M7 11h4M7 14.5h6M14 14.5h3M15.5 11h1.5"/>',
      OrbitGlyph.headphones => '<path d="M4 14v-2a8 8 0 0 1 16 0v2"/>'
          '<rect x="4" y="12.5" width="4" height="6.2" rx="1.6"/>'
          '<rect x="16" y="12.5" width="4" height="6.2" rx="1.6"/>',
      OrbitGlyph.stopCircle => '<circle cx="12" cy="12" r="8.5"/>'
          '<rect x="8.6" y="8.6" width="6.8" height="6.8" rx="1.5" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.pip => '<rect x="3.5" y="5.5" width="17" height="13" rx="3"/>'
          '<rect x="12.2" y="12.6" width="6.2" height="4" rx="1.2" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.fullscreen =>
        '<path d="M8.5 4H5.5A1.5 1.5 0 0 0 4 5.5v3M15.5 4h3A1.5 1.5 0 0 1 20 5.5v3M20 15.5v3a1.5 1.5 0 0 1-1.5 1.5h-3M8.5 20h-3A1.5 1.5 0 0 1 4 18.5v-3"/>',
      OrbitGlyph.fullscreenExit =>
        '<path d="M4 9h3.5A1.5 1.5 0 0 0 9 7.5V4M20 9h-3.5A1.5 1.5 0 0 1 15 7.5V4M15 20v-3.5a1.5 1.5 0 0 1 1.5-1.5H20M9 20v-3.5A1.5 1.5 0 0 0 7.5 15H4"/>',
      OrbitGlyph.speed => '<path d="M4.5 16.5a8 8 0 1 1 15 0M12 13.2l3.2-3.7"/>'
          '<circle cx="12" cy="13.4" r="1.2" fill="#FFFFFF" stroke="none"/>',
      OrbitGlyph.portrait =>
        '<rect x="7" y="3.5" width="10" height="17" rx="2.4"/>'
            '<path d="M10.5 17.5h3"/>',
      OrbitGlyph.landscape =>
        '<rect x="3.5" y="7" width="17" height="10" rx="2.4"/>'
            '<path d="M17.5 10.5v3"/>',
      OrbitGlyph.close => '<path d="M6 6l12 12M18 6 6 18"/>',
      OrbitGlyph.check => '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
      OrbitGlyph.checkCircle => filled
          ? '<path d="M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0Z'
              'M7.6 12.4a1 1 0 0 1 1.4-1.4l1.9 1.9 4.2-4.4a1 1 0 0 1 1.4 1.4l-4.9 5.1a1 1 0 0 1-1.4 0L7.6 12.4Z" $_whiteEvenOdd/>'
          : '<circle cx="12" cy="12" r="8.5"/>'
              '<path d="m8.3 12.2 2.6 2.6 4.9-5.2"/>',
      OrbitGlyph.circle => '<circle cx="12" cy="12" r="8.5"/>',
      OrbitGlyph.folder => filled
          ? '<path d="M3 7.4A2.2 2.2 0 0 1 5.2 5.2h3.9c.6 0 1.15.27 1.52.74l1.2 1.51c.19.24.48.38.78.38h6.2A2.2 2.2 0 0 1 21 10.03V17.6a2.2 2.2 0 0 1-2.2 2.2H5.2A2.2 2.2 0 0 1 3 17.6V7.4Z" $_whiteFill/>'
          : '<path d="M3.5 7.5A1.5 1.5 0 0 1 5 6h4l2 2.2h8a1.5 1.5 0 0 1 1.5 1.5v8.8a1.5 1.5 0 0 1-1.5 1.5H5a1.5 1.5 0 0 1-1.5-1.5v-11Z"/>',
      OrbitGlyph.search =>
        '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
      OrbitGlyph.library => filled
          ? '<path d="M6.5 4.5h11a3 3 0 0 1 3 3v9a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3v-9a3 3 0 0 1 3-3Z'
              'M7.15 9.1a1.55 1.55 0 1 0 3.1 0a1.55 1.55 0 1 0-3.1 0Z'
              'M5.9 16.7l3.7-4.1a1 1 0 0 1 1.5 0l1.9 2.1 1.6-1.7a1 1 0 0 1 1.5 0l2.1 2.3a.85.85 0 0 1-.63 1.42H6.53a.85.85 0 0 1-.63-1.42Z" $_whiteEvenOdd/>'
          : '<rect x="3.5" y="4.5" width="17" height="15" rx="3"/>'
              '<circle cx="8.6" cy="9.3" r="1.5"/>'
              '<path d="m4.5 17 4.7-4.4a1.4 1.4 0 0 1 1.9 0l2 1.9 1.5-1.4a1.4 1.4 0 0 1 1.9 0l2.7 2.6"/>',
      OrbitGlyph.recent => filled
          ? '<path d="M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0Z'
              'M11.15 7.6a.85.85 0 0 1 1.7 0v3.85l2.5 1.55a.85.85 0 0 1-.9 1.44l-2.9-1.8a.85.85 0 0 1-.4-.72V7.6Z" $_whiteEvenOdd/>'
          : '<circle cx="12" cy="12" r="8"/><path d="M12 7.8V12l2.9 1.8"/>',
      OrbitGlyph.settings => filled
          ? '<path d="M4 7h9.5M18.5 7H20M4 12h3.5M12.5 12H20M4 17h7.5M16.5 17H20"/>'
              '<circle cx="16" cy="7" r="2.7" $_whiteFill/>'
              '<circle cx="10" cy="12" r="2.7" $_whiteFill/>'
              '<circle cx="14" cy="17" r="2.7" $_whiteFill/>'
          : '<path d="M4 7h9.5M18.5 7H20M4 12h3.5M12.5 12H20M4 17h7.5M16.5 17H20"/>'
              '<circle cx="16" cy="7" r="2"/>'
              '<circle cx="10" cy="12" r="2"/>'
              '<circle cx="14" cy="17" r="2"/>',
      OrbitGlyph.move =>
        '<path d="M3.5 8.5V7A1.5 1.5 0 0 1 5 5.5h4l2 2.2h4.5a1.5 1.5 0 0 1 1.5 1.5V12"/>'
            '<path d="M3.5 8.5v8.7a1.5 1.5 0 0 0 1.5 1.5h4.5M13 17.5h7.5M17.5 14.5l3 3-3 3"/>',
      OrbitGlyph.copy => '<rect x="8" y="8" width="11.5" height="11.5" rx="2.5"/>'
          '<path d="M16 8V6.5A2.5 2.5 0 0 0 13.5 4H6.5A2.5 2.5 0 0 0 4 6.5v7A2.5 2.5 0 0 0 6.5 16H8"/>',
      OrbitGlyph.info => filled
          ? '<path d="M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0Z'
              'M10.9 8a1.1 1.1 0 1 0 2.2 0a1.1 1.1 0 1 0-2.2 0Z'
              'M11.05 11.6a.95.95 0 0 1 1.9 0v4.4a.95.95 0 0 1-1.9 0v-4.4Z" $_whiteEvenOdd/>'
          : '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5"/>'
              '<circle cx="12" cy="8" r="1" $_whiteFill/>',
      OrbitGlyph.archive => filled
          ? '<rect x="3.5" y="4" width="17" height="4.4" rx="1.4" $_whiteFill/>'
              '<path d="M5 9.6h14v8.2a2.2 2.2 0 0 1-2.2 2.2H7.2A2.2 2.2 0 0 1 5 17.8V9.6Z'
              'M9.5 13.5a.9.9 0 0 1 .9-.9h3.2a.9.9 0 0 1 0 1.8h-3.2a.9.9 0 0 1-.9-.9Z" $_whiteEvenOdd/>'
          : '<rect x="4" y="4.5" width="16" height="4" rx="1.2"/>'
              '<path d="M5.5 8.5V18a1.5 1.5 0 0 0 1.5 1.5h10a1.5 1.5 0 0 0 1.5-1.5V8.5M10 12.5h4"/>',
      OrbitGlyph.unarchive =>
        '<rect x="4" y="4.5" width="16" height="4" rx="1.2"/>'
            '<path d="M5.5 8.5V18a1.5 1.5 0 0 0 1.5 1.5h10a1.5 1.5 0 0 0 1.5-1.5V8.5M12 16.5v-4M10 14.5l2-2 2 2"/>',
      OrbitGlyph.cloud => filled
          ? '<path d="M7.5 19h9.5a4.4 4.4 0 0 0 1-8.68A6.2 6.2 0 0 0 6.3 9.1 4.9 4.9 0 0 0 7.5 19Z" $_whiteFill/>'
          : '<path d="M7.5 18.5h9.5a4 4 0 0 0 .9-7.9A5.7 5.7 0 0 0 6.8 9.4 4.5 4.5 0 0 0 7.5 18.5Z"/>',
      OrbitGlyph.cloudCheck => filled
          ? '<path d="M7.5 19h9.5a4.4 4.4 0 0 0 1-8.68A6.2 6.2 0 0 0 6.3 9.1 4.9 4.9 0 0 0 7.5 19Z'
              'M8.5 13.7a.9.9 0 0 1 1.3-1.3l1.3 1.3 2.9-3a.9.9 0 0 1 1.3 1.3l-3.6 3.7a.9.9 0 0 1-1.3 0L8.5 13.7Z" $_whiteEvenOdd/>'
          : '<path d="M7.5 18.5h9.5a4 4 0 0 0 .9-7.9A5.7 5.7 0 0 0 6.8 9.4 4.5 4.5 0 0 0 7.5 18.5Z"/>'
              '<path d="m9.5 13.7 1.7 1.7 3.3-3.5"/>',
      OrbitGlyph.wifi =>
        '<path d="M4 10a11.3 11.3 0 0 1 16 0M7 13.2a7 7 0 0 1 10 0M9.8 16.3a2.9 2.9 0 0 1 4.4 0"/>'
            '<circle cx="12" cy="19" r=".8" $_whiteFill/>',
      OrbitGlyph.battery =>
        '<rect x="3" y="7.5" width="15.5" height="9" rx="2.5"/>'
            '<path d="M21 10.5v3M7.8 9.2 5.8 12.5h3.4l-2 3.5"/>',
      OrbitGlyph.palette =>
        '<path d="M12 3.5a8.5 8.5 0 1 0 0 17c1.2 0 2-.8 2-1.9 0-.5-.2-1-.5-1.3-.3-.4-.5-.8-.5-1.3 0-1.1.9-1.9 2-1.9h1.5a4 4 0 0 0 4-4c0-3.8-3.8-6.6-8.5-6.6Z"/>'
            '<circle cx="7.8" cy="11" r="1" $_whiteFill/>'
            '<circle cx="10.5" cy="7.5" r="1" $_whiteFill/>'
            '<circle cx="14.5" cy="7.8" r="1" $_whiteFill/>',
      OrbitGlyph.code =>
        '<path d="m8.5 8-4 4 4 4M15.5 8l4 4-4 4M13.5 5.5l-3 13"/>',
      OrbitGlyph.balance =>
        '<path d="M12 4.5v15M7 19.5h10M5.5 7.5h13M5.5 7.5 3 13.5a3 3 0 0 0 5 0L5.5 7.5ZM18.5 7.5 16 13.5a3 3 0 0 0 5 0l-2.5-6Z"/>',
      OrbitGlyph.shield => filled
          ? '<path d="M12 3.1 19.4 6.2v5.6c0 4.55-3.02 8.05-7.4 9.3-4.38-1.25-7.4-4.75-7.4-9.3V6.2L12 3.1Z" $_whiteFill/>'
          : '<path d="M12 3.5 19 6.5v5.2c0 4.3-2.8 7.6-7 8.8-4.2-1.2-7-4.5-7-8.8V6.5l7-3Z"/>',
      OrbitGlyph.shieldCheck => filled
          ? '<path d="M12 3.1 19.4 6.2v5.6c0 4.55-3.02 8.05-7.4 9.3-4.38-1.25-7.4-4.75-7.4-9.3V6.2L12 3.1Z'
              'M8.1 12.1a.9.9 0 0 1 1.3-1.3l1.6 1.6 3.7-3.9a.9.9 0 0 1 1.3 1.3l-4.3 4.5a.9.9 0 0 1-1.3 0L8.1 12.1Z" $_whiteEvenOdd/>'
          : '<path d="M12 3.5 19 6.5v5.2c0 4.3-2.8 7.6-7 8.8-4.2-1.2-7-4.5-7-8.8V6.5l7-3Z"/>'
              '<path d="m8.8 12 2.2 2.2 4.2-4.4"/>',
      OrbitGlyph.key => '<circle cx="8" cy="15" r="3.5"/>'
          '<path d="m10.5 12.5 8-8M15.5 7.5l2.5 2.5M13.5 9.5l2 2"/>',
      OrbitGlyph.fingerprint =>
        '<path d="M12 10.5v5.5M9 12.5v3.8c0 1.4.4 2.7 1 3.7M15 11.5v4.2c0 1.6-.5 3.1-1.4 4.3"/>'
            '<path d="M6.2 10.2a6 6 0 0 1 11.6 0M8.8 7.8a3.8 3.8 0 0 1 6.4 0M5.8 14.5c.2 1.8.8 3.5 1.8 4.8M18.2 13.5c-.1 1.6-.5 3.2-1.2 4.5"/>',
      OrbitGlyph.swapVert =>
        '<path d="M8 4.5v15M4.5 8 8 4.5 11.5 8M16 19.5v-15M12.5 16l3.5 3.5 3.5-3.5"/>',
      OrbitGlyph.priority => '<path d="M5 4h14M12 20V9M8 13l4-4 4 4"/>',
      OrbitGlyph.alert =>
        '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5v5.5"/>'
            '<circle cx="12" cy="16.3" r="1" $_whiteFill/>',
      OrbitGlyph.warning =>
        '<path d="M12 4.2 21 19H3L12 4.2Z"/><path d="M12 9.5v4"/>'
            '<circle cx="12" cy="16.3" r="1" $_whiteFill/>',
      OrbitGlyph.searchOff =>
        '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5M8.5 8.5l5 5M13.5 8.5l-5 5"/>',
      OrbitGlyph.pieChart => '<path d="M11 4.2A8.5 8.5 0 1 0 19.8 13H11V4.2Z"/>'
          '<path d="M14 3.3A8.5 8.5 0 0 1 20.7 10H14V3.3Z"/>',
      OrbitGlyph.textDecrease =>
        '<path d="M3.5 17 7.8 6.5 12 17M5 13.5h5.6M15 11.5h6"/>',
      OrbitGlyph.textIncrease =>
        '<path d="M3.5 17 7.8 6.5 12 17M5 13.5h5.6M18 8.5v6M15 11.5h6"/>',
      OrbitGlyph.textSize =>
        '<path d="M3.5 17 7.8 6.5 12 17M5 13.5h5.6M15 17l3-7.5 3 7.5M16.2 14.5h3.6"/>',
      OrbitGlyph.send => '<path d="M20.5 4 3.5 10.5l6.2 2.3 2.3 6.2L20.5 4Z"/>'
          '<path d="m9.7 12.8 4.6-4.6"/>',
      OrbitGlyph.phone =>
        '<path d="M7.2 4.5h2.6l1.2 3.6-1.8 1.3a11 11 0 0 0 5.4 5.4l1.3-1.8 3.6 1.2v2.6a1.8 1.8 0 0 1-1.9 1.8C10.2 18 6 13.8 5.4 6.4a1.8 1.8 0 0 1 1.8-1.9Z"/>',
      OrbitGlyph.globe => '<circle cx="12" cy="12" r="8.5"/>'
          '<path d="M3.8 12h16.4M12 3.5a13 13 0 0 1 0 17M12 3.5a13 13 0 0 0 0 17"/>',
    };

var _svgCacheConfigured = false;

void _configureSvgCache() {
  if (_svgCacheConfigured) return;
  _svgCacheConfigured = true;
  if (svg.cache.maximumSize < 300) svg.cache.maximumSize = 300;
}

Map<OrbitGlyph, SvgStringLoader> _buildLoaders({required bool filled}) {
  _configureSvgCache();
  return {
    for (final glyph in OrbitGlyph.values)
      glyph:
          SvgStringLoader('$_svgOpen${_body(glyph, filled: filled)}$_svgClose'),
  };
}

final Map<OrbitGlyph, SvgStringLoader> _outlineLoaders =
    _buildLoaders(filled: false);
final Map<OrbitGlyph, SvgStringLoader> _filledLoaders =
    _buildLoaders(filled: true);

/// A single rounded line glyph from Orbit's icon family.
class OrbitIcon extends StatelessWidget {
  const OrbitIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.semanticLabel,
  });

  final OrbitGlyph glyph;
  final double size;
  final Color? color;
  final bool filled;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tint =
        color ?? IconTheme.of(context).color ?? OrbitColors.textPrimary;
    final loader = (filled ? _filledLoaders : _outlineLoaders)[glyph]!;
    final picture = SvgPicture(
      loader,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
    if (semanticLabel == null) return ExcludeSemantics(child: picture);
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(child: picture),
    );
  }
}
