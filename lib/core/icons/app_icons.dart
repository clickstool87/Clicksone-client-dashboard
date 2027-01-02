import 'package:flutter/material.dart';

/// Every icon the app uses, in one place, so all screens look the same.
///
/// Style: Material Symbols "Rounded" only (Google's open-source icon set,
/// Apache 2.0, bundled with Flutter, so no extra package). Never mix in the
/// outlined or sharp variants, and never use emojis: the emojis in the Figma
/// file are prototype placeholders only.
///
/// Usage: `Icon(AppIcons.search)` instead of `Icon(Icons.search)`.
abstract final class AppIcons {
  // Navigation bar. Use the filled icon for the selected tab and the
  // outline icon for the others.
  static const home = Icons.home_rounded;
  static const homeOutline = Icons.home_outlined;
  static const services = Icons.design_services_rounded;
  static const servicesOutline = Icons.design_services_outlined;
  static const messages = Icons.chat_bubble_rounded;
  static const messagesOutline = Icons.chat_bubble_outline_rounded;
  static const profile = Icons.person_rounded;
  static const profileOutline = Icons.person_outline_rounded;

  // Actions.
  static const back = Icons.arrow_back_rounded;
  static const forward = Icons.arrow_forward_rounded;
  static const close = Icons.close_rounded;
  static const error = Icons.error_rounded;
  static const info = Icons.info_rounded;
  static const check = Icons.check_rounded;
  static const search = Icons.search_rounded;
  static const notifications = Icons.notifications_none_rounded;
  static const settings = Icons.settings_rounded;
  static const send = Icons.send_rounded;
  static const attach = Icons.attach_file_rounded;
  static const sparkle = Icons.auto_awesome_rounded;
  static const logout = Icons.logout_rounded;
  static const delete = Icons.delete_outline_rounded;

  // Profile picture and business card.
  static const camera = Icons.photo_camera_rounded;
  static const gallery = Icons.photo_library_rounded;
  static const businessCard = Icons.badge_rounded;
  static const organization = Icons.business_rounded;
  static const jobTitle = Icons.work_rounded;
  static const phone = Icons.call_rounded;
  static const web = Icons.language_rounded;
  static const edit = Icons.edit_rounded;
  static const share = Icons.ios_share_rounded;
  static const contact = Icons.person_add_alt_1_rounded;
  static const save = Icons.download_rounded;

  // Forms and account.
  static const email = Icons.mail_rounded;
  static const emailOutline = Icons.mail_outline_rounded;
  static const lock = Icons.lock_rounded;
  static const lockOutline = Icons.lock_outline_rounded;
  static const show = Icons.visibility_rounded;
  static const hide = Icons.visibility_off_rounded;
  static const location = Icons.location_on_rounded;
  static const verified = Icons.check_circle_rounded;
  static const key = Icons.key_rounded;
  static const code = Icons.pin_rounded;

  // Status and details.
  static const star = Icons.star_rounded;
  static const clock = Icons.schedule_rounded;
  static const pending = Icons.hourglass_empty_rounded;
  static const chat = Icons.forum_rounded;
  static const read = Icons.done_all_rounded;
  static const sent = Icons.done_rounded;
  static const notificationsActive = Icons.notifications_active_rounded;
  static const notificationsOff = Icons.notifications_off_rounded;
  static const orders = Icons.receipt_long_rounded;
  static const cancel = Icons.cancel_rounded;
  static const delivery = Icons.local_shipping_rounded;

  // Dark mode.
  static const darkMode = Icons.dark_mode_rounded;
  static const lightMode = Icons.light_mode_rounded;
  static const systemMode = Icons.brightness_auto_rounded;

  // Services, one per specialist. Phosphor Icons (Fill), open source
  // (MIT, font and licence in assets/fonts/phosphor): one drawing style,
  // white on the service's colour tile. The same icon is used on the
  // Service page, Profile "Active Services" and Orders.
  static const fontFamily = 'PhosphorFill';
  static const IconData branding = IconData(
    0xe478,
    fontFamily: fontFamily,
  ); // tag
  static const IconData uiUx = IconData(
    0xe6d6,
    fontFamily: fontFamily,
  ); // layout
  static const IconData website = IconData(
    0xe0f4,
    fontFamily: fontFamily,
  ); // browser
  static const IconData presentation = IconData(
    0xe656,
    fontFamily: fontFamily,
  ); // presentationChart
  static const IconData print = IconData(
    0xe346,
    fontFamily: fontFamily,
  ); // newspaperClipping
  static const IconData motion = IconData(
    0xe8c2,
    fontFamily: fontFamily,
  ); // filmSlate
  static const IconData video = IconData(
    0xe4da,
    fontFamily: fontFamily,
  ); // videoCamera
  static const IconData graphic = IconData(
    0xe6c8,
    fontFamily: fontFamily,
  ); // palette
  static const IconData illustration = IconData(
    0xe6f0,
    fontFamily: fontFamily,
  ); // paintBrush
  static const IconData socialMedia = IconData(
    0xe1e0,
    fontFamily: fontFamily,
  ); // deviceMobile
  static const IconData advertising = IconData(
    0xe324,
    fontFamily: fontFamily,
  ); // megaphone
  static const IconData ecommerce = IconData(
    0xe416,
    fontFamily: fontFamily,
  ); // shoppingBag
  static const IconData newsletter = IconData(
    0xe218,
    fontFamily: fontFamily,
  ); // envelopeSimple
  static const IconData fashion = IconData(
    0xe670,
    fontFamily: fontFamily,
  ); // tShirt
}
