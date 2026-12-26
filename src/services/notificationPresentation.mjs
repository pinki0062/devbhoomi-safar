// Preserve SOS presentation and enable ordinary Admin notifications without siren.
export function notificationPresentation(notification) {
  const data = notification?.request?.content?.data;
  const visible = data?.dsafarSosAlarm === true || data?.dsafarAdminMessage === true;
  return {shouldShowBanner:visible,shouldShowList:visible,shouldPlaySound:visible,shouldSetBadge:false};
}
let installed = false;
export function installNotificationPresentation(notifications) {
  if (installed) return;
  notifications.setNotificationHandler({handleNotification:async notification => notificationPresentation(notification)});
  installed = true;
}
export function isAdminMessageResponse(response) {
  return response?.notification?.request?.content?.data?.dsafarAdminMessage === true;
}
