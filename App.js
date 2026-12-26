import { personalRoundTripInput, roundTripQuoteKey, roundTripQuoteMatches } from './src/services/roundTrip.mjs';
import { friendlyError, userErrorMessage } from './src/services/userFacingErrors.mjs';
import { makePhotoUploadKey } from './src/services/photoBinary.mjs';
import { uuidFromHex } from './src/services/hotelRegistration.mjs';
import { hotelStatus, hotelName, hotelSubtitle, hotelImageType, displayLocation } from './src/services/hotelPresentation.mjs';
import { getFormGuidance, formHint, FORM_HINT_COLOR } from './src/services/formGuidance.mjs';
import { getDriverDocumentChecklist, documentApprovalBlock, DRIVER_DOCUMENT_LABELS, indiaDate } from './src/services/driverDocumentRequirements.mjs';

import React, { useState, useEffect, useRef } from 'react';
import * as Location from 'expo-location';
import * as TaskManager from 'expo-task-manager';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { MaterialCommunityIcons } from '@expo/vector-icons';
import { premium, premiumLayout, premiumIconNames, createPremiumTravelStyles } from './src/ui/premiumTravelTheme';
import { ROOM_FACILITIES, roomDraft, roomTypeLabel, roomTypeOptions, bedTypeOptions, roomDetailLabel, stepRoomCount, allocateRoomGuests } from './src/services/hotelRoomDetails.mjs';
import { createAdAudioPreference } from './src/services/adAudioPreference.mjs';
import { adAssetKind, mergeAdPickerSelection } from './src/services/adPosterSelection.mjs';
import * as ImagePicker from 'expo-image-picker';
import * as DocumentPicker from 'expo-document-picker';
import { createVideoPlayer } from 'expo-video';
import { AdvertisementFrame, AdvertisementImage, AdvertisementVideo, AdvertisementPreview } from './src/services/AdvertisementMedia';
import { adPreviewItems } from './src/services/adMediaFit.mjs';
import MapView, { Marker, Polyline, PROVIDER_GOOGLE } from 'react-native-maps';
import tourismMasterDataV129 from './src/data/tourismMasterDataV129.json';
import { getCurrentPickupAddress, getDrivingRoute, searchGooglePlaces, getGooglePlaceDetails } from './src/services/maps';
import {
  View, Text, ScrollView, TouchableOpacity, Image, ImageBackground, Animated, Dimensions,
  StyleSheet, SafeAreaView, StatusBar, Alert, Linking, Share, KeyboardAvoidingView, Platform, AppState, ActivityIndicator, BackHandler, AccessibilityInfo
} from 'react-native';
import { supabase, isSupabaseConfigured } from './src/services/supabase';
import { startMobilePhoneLogin, finishMobilePhoneLogin } from './src/services/mobilePhoneLogin';
import { DriverFocusedInput as TextInput, DriverFocusContext, useDriverFocusController } from './src/services/DriverFocusedInput';
import DemoMode from './src/screens/DemoMode';
import DriverRegistration from './src/screens/DriverRegistration';
import HotelRegistration from './src/screens/HotelRegistration';
import { driverRegistrationSubmitted } from './src/services/partnerRegistration.mjs';
import { pushRegistration } from './src/services/pushRegistration';
import { installNotificationPresentation, isAdminMessageResponse } from './src/services/notificationPresentation.mjs';
import SosAlarmDuty from './src/services/SosAlarmDuty';
import EmergencyButton, { useLocalEmergencyAlarm } from './src/services/EmergencyButton';
import {
  signOut, upsertMyProfile, getMyDriverRegistrationSnapshot, submitMyCompleteDriverRegistration, getMyHotelRegistrationSnapshot, submitMyCompleteHotelRegistration, publishMyPersonalOutstationRoute,
  createTaxiBooking, quotePersonalRoundTrip, bookPersonalRoundTrip, quoteTaxiFare, quoteTaxiRouteFare, quoteNearestDriverTaxiFare, quoteLocalTaxiFareEstimate, getAdminTaxiRouteFares, saveAdminTaxiRouteFare, getAdminPublishedDriverRoutes, listApprovedTourPackages, createTourBooking,
  createParcelBooking, cancelPendingParcelBooking, createComplaint, getMyTaxiBookings, cancelMyTaxiBooking, getMyPendingSharingRequests, reviewMySharingBooking, getMySharingHomePickupAdvances, getMyPendingHomePickupRequests, decideMySharingHomePickup, confirmSharingHomePickupAdvance,
  getMyHotelBookings, getMyTourBookings, getMyParcelBookings, getMyTripParcels, setMyParcelInTransit, listMyParcelHandoverCodes, generateParcelHandoverOtp, verifyMyParcelOtp,
  getAvailableHotels, getAvailableSharedTrips, createHotelBooking,
  cancelHotelBooking, createSharedTaxiTrip, createSharedTaxiRoundTrip, getAvailableSharingRoundTrips, bookSharingRoundTrip, bookSharingSeats,
  cancelSharingBooking, getMySharingBookings, getMySharingPassengerInsurance, getMySharingTrips, getSharingTripSeatMap, bookSharingSeatNumbers, bookSharingSeatNumbersWithPassengers, updateMySharingTripStatus, markMySharingDriverArrived, cancelMySharingTripEmergency, getMyPartnerFinancialHistory, getAdminPartnerFinancialSummary, getAdminPartnerFinancialLedger, getAdminPaymentGatewaySettings, saveAdminPaymentGatewaySettings, getAdminPaymentTransactions, getAdminSecurityDepositSettings, saveAdminSecurityDepositSettings, applyAdminPartnerPenalty, applyPartnerPenaltyToPayout, registerMyDriverProfile, addMyVehicle, getMyVehicles, getAdminVehiclesForSeatLayout, saveAdminVehicleSeatLayout,
  getMyDriverProfile, setMyDriverOnline, requestVehicleReplacementDriver, approveVehicleReplacementAsOwner, reviewAdminVehicleReplacement, getMyVehicleDriverChanges, searchApprovedReplacementDrivers, getAdminVehicleDriverChangeRequests, updateMyPrebookingPresence, clearMyPrebookingPresence, updateTaxiLiveLocation, getTaxiDriverLiveLocation, createSharingTripPublicLiveMapLink, revokeSharingTripPublicLiveMapLink, stopTaxiLiveLocationSharing, getAdminTaxiFinanceReport, getAdminLocalTaxiDispatchStats, getAdminTaxiDriverLiveLocation, getAdminPendingDriverVehicles, reviewAdminDriverVehicle, verifyAdminVehicleRcCapacity, setAdminVehicleFareClass, getDriverAvailableServiceAreas, setMyDriverServiceAreas, assignAdminDriverServiceAreas, getOpenTaxiBookings, acceptTaxiBooking, passTaxiBooking, getMyLocalTaxiDispatchStats, respondToLocalTaxiFare, getMyActiveTaxiRides, updateTaxiRideStatus, generateTaxiRideStartOtp, verifyTaxiRideStartOtp, getMyDriverDocuments, getMyDriverBookingHistory, getMyDriverEarnings, uploadMyDriverDocument, getAdminPendingDriverDocuments, reviewAdminDriverDocument, getDriverDocumentSignedUrl, getAdminDriverRcDocumentUrl, registerMyHotel, saveMyHotelRoom, archiveMyHotelRoom, getMyHotels, setMyHotelRoomActive, updateMyHotelLocation,
  getMyHotelOwnerBookings, confirmHotelOwnerBooking, generateHotelCheckinOtp, verifyHotelCheckinOtp, rejectHotelOwnerBooking, getOrCreateHotelBookingChat, getHotelBookingChatMessages, sendHotelBookingChatMessage, subscribeToHotelBookingChat,
  getAdminPendingDrivers, getAdminDriverManagementList, getAdminHotelManagementList, getAdminVehicleManagementList, getAdminDriverApprovalChecklist, getAdminPendingHotels, setAdminDriverStatus, assignAdminVehicleOwner,
  setAdminHotelStatus, getAdminFareRules, getAdminBookings, getAdminSharingTaxiBookings, getAdminSharingPassengerInsurance, getAdminComplaints, updateAdminComplaintStatus, updateMyRoomInventory, getMyRoomInventory, createAdminFareRule, getAdminProfiles, setAdminCustomerAccountStatus, uploadMyHotelImage, getMyHotelImages, getAdminPendingHotelImages, setAdminHotelImageStatus, getAdminPendingHotelDocuments, setAdminHotelDocumentStatus, uploadMyHotelDocument, getMyHotelDocuments, getHotelSupportThreads, getHotelSupportMessages, sendHotelSupportMessage, getHotelChatAttachmentUrl, getUnifiedSupportThreads, createUnifiedSupportThread, getUnifiedSupportMessages, sendUnifiedSupportMessage, requestSupportAiAnswer, getAdminDashboardSummary, getAdminSosIncidents, getAdminSosIncidentSummary, updateAdminSosIncident, createCustomerSosIncident, createDriverSosIncident, getAdminDocumentExpiryAlerts, setAdminPartnerDocumentExpiry, getAdminOtpVerificationReport, getAdminCustomerBookingAnalytics, getAdminAds, getActiveAdvertisements, uploadAdminAdImage, uploadAdminAdMedia, attachAdminAdMedia, createAdminAd, setAdminAdStatus, deleteAdminAd, getAdminOperatorAccounts, saveAdminOperator, setAdminOperatorActive, getOwnerAuditLogs, getMyAdminAccess, getAdminServiceAreas, setAdminHillDrivingWindow, setAdminTwoWheelerDistanceLimit, getAdminTaxiSetupReadiness, saveAdminServiceArea, saveAdminServiceAreaBoundary, setAdminServiceAreaStatus, bulkSetAdminServiceAreaTerrain, getAdminTourPackages, saveAdminTourPackage, setAdminTourPackageStatus, uploadAdminTourPackageImage, setAdminTourPackageImage, getPublishedTourismDestinations, getAdminTourismDestinations, saveAdminTourismDestination, setAdminTourismDestinationStatus, importAdminTourismDestinations,
  getCharDhamRates, createCharDhamBooking, getMyCharDhamBookings, getAdminCharDhamBookings, getAdminEligibleCharDhamDrivers, adminAssignCharDhamDriver, getDriverCharDhamBookings, adminSetCharDhamRate, getAdminParcelBookings, getAdminParcelOtpStatus, updateAdminParcelBooking, getMyNotifications, getMyUnreadNotificationCount, markMyNotificationRead, adminSendPartnerMessage, getMyPartnerDeclarationStatus, acceptMyPartnerDeclaration, getPartnerDeclarationDocument, registerMyVehicleOwner, getAdminPendingVehicleOwners, reviewAdminVehicleOwner, getPlatformServiceSettings, setAdminPlatformService, getMyPersonalOutstationRoutes, deactivateMyPersonalOutstationRoute, getDriverSubscriptionOverview, getLaunchCommerceSettings, updatePassengerInsuranceTarget, requestDriverSubscription, getAdminDriverSubscriptionPayments, reviewAdminDriverSubscriptionPayment, startAdminDriverSubscriptionTrial, getAdminPartnerSubscriptionSettings, setAdminPartnerSubscriptionEnabled, getAdminPartnerSubscriptionPlans, getAdminPartnerSubscriptions, getAdminPartnerRuleDocuments, saveAdminPartnerRuleDocument, upsertAdminPartnerSubscriptionPlan, startAdminPartnerSubscriptionTrial, activateAdminPartnerSubscription, verifyAdminSecretEntry
} from './src/services/backend';

const MODE_FARE_VEHICLES=[['sedan','Sedan / Hatchback'],['max_bolero','Max / Bolero'],['suv_muv','Ertiga / SUV-MUV'],['innova_crysta','Innova Crysta'],['tempo_traveller','Tempo Traveller']];
const MODE_FARE_KEYS=['sharing','personal'].flatMap(mode=>MODE_FARE_VEHICLES.map(([key])=>mode+'_'+key));
const modeFareLabel=key=>{const mode=String(key||'').startsWith('sharing_')?'Sharing':String(key||'').startsWith('personal_')?'Personal':null;return mode?mode+' · '+(MODE_FARE_VEHICLES.find(([v])=>key===mode.toLowerCase()+'_'+v)?.[1]||key):key;};
// Brand public-facing system messages without changing stored roles or permissions.
const publicBrandMessage = (value) => String(value ?? '')
  .replace(/\badmin\s*[/&-]\s*operator\b/gi, 'Devbhoomi Safar')
  .replace(/\badmin\s+operator\b/gi, 'Devbhoomi Safar')
  .replace(/\b(?:admin|operator)\b/gi, 'Devbhoomi Safar')
  .replace(/एडमिन|ऑपरेटर/g, 'Devbhoomi Safar');

const TAXI_BACKGROUND_LOCATION_TASK = 'devbhoomi-taxi-background-location';
const TAXI_BACKGROUND_BOOKING_KEY = 'devbhoomi_active_taxi_location_booking';

// This task must be registered at module scope so Android can deliver updates
// while the app UI is backgrounded. It uploads only the active ride's location.
TaskManager.defineTask(TAXI_BACKGROUND_LOCATION_TASK, async ({ data, error }) => {
  if (error) {
    console.warn('Background taxi location task failed:', error.message || error);
    return;
  }
  const locations = data?.locations || [];
  if (!locations.length) return;
  try {
    const bookingId = await AsyncStorage.getItem(TAXI_BACKGROUND_BOOKING_KEY);
    if (!bookingId) return;
    let shareType = 'taxi';
    let { data: stillActive, error: statusError } = await supabase.rpc('driver_check_taxi_location_share_active', { p_booking_id: bookingId });
    if (statusError || stillActive !== true) {
      const sharedStatus = await supabase.rpc('driver_check_shared_taxi_location_share_active', { p_trip_id: bookingId });
      stillActive = sharedStatus.data; statusError = sharedStatus.error; shareType = 'sharing';
    }
    if (statusError || stillActive !== true) {
      await Location.stopLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK).catch(() => {});
      await AsyncStorage.removeItem(TAXI_BACKGROUND_BOOKING_KEY);
      return;
    }
    const position = locations[locations.length - 1];
    const c = position.coords || {};
    if (typeof c.latitude !== 'number' || typeof c.longitude !== 'number') return;
    const upload = shareType === 'sharing'
      ? await supabase.rpc('driver_update_shared_taxi_live_location', { p_trip_id: bookingId, p_latitude: c.latitude, p_longitude: c.longitude, p_accuracy_meters: c.accuracy ?? null, p_heading: c.heading ?? null, p_speed_mps: c.speed ?? null })
      : await supabase.rpc('driver_update_taxi_live_location', { p_booking_id: bookingId, p_latitude: c.latitude, p_longitude: c.longitude, p_accuracy_meters: c.accuracy ?? null, p_heading: c.heading ?? null, p_speed_mps: c.speed ?? null });
    if (upload.error) console.warn('Background taxi location upload failed:', upload.error.message);
  } catch (taskError) {
    console.warn('Background taxi location task error:', taskError?.message || taskError);
  }
});

const GREEN = '#149BD7'; // Sky Blue primary taxi action
const SUCCESS = '#16834A'; // Semantic success status
const DARK = '#102B43'; // Deep blue premium brand color
const ORANGE = '#FF8A2A';

// Admin-only visual theme. Other app panels keep their existing theme.
const ADMIN_SKY = GREEN; // Preserve the existing Sky Blue brand color in Admin
const ADMIN_DEEP = DARK;
const ADMIN_ORANGE = ORANGE; // Preserve the existing Orange brand accent

// Keep these keys aligned with the live Owner RPC allowlist. Labels are presentation only.
const ADMIN_OPERATOR_PERMISSION_OPTIONS = [
  { key:'driver_verification', label:'Driver & Vehicle Verification', hindi:'ड्राइवर और वाहन सत्यापन', description:'Driver documents, vehicle checks और approval.' },
  { key:'hotel_verification', label:'Hotel Verification', hindi:'होटल सत्यापन', description:'Hotel Owner और hotel documents की जाँच.' },
  { key:'hotel_media_review', label:'Hotel Photos & Media', hindi:'होटल फोटो और मीडिया', description:'Hotel photos और uploaded media review.' },
  { key:'hotel_support', label:'Hotel Owner Support', hindi:'होटल मालिक सहायता', description:'Hotel support inbox और chat संभालें.' },
  { key:'booking_management', label:'Booking Management', hindi:'बुकिंग प्रबंधन', description:'Taxi, Sharing, Parcel और Tour booking workflows.' },
  { key:'complaints', label:'Complaints Review', hindi:'शिकायत समीक्षा', description:'Customer और partner complaints पर कार्रवाई.' },
  { key:'advertisements', label:'Ads & Communication', hindi:'विज्ञापन और संचार', description:'Advertisement records और campaign status.' },
  { key:'fare_management', label:'Fare Management', hindi:'किराया प्रबंधन', description:'Fare rules और route fare review.' },
  { key:'service_area_management', label:'Service Areas & Controls', hindi:'सेवा क्षेत्र और नियंत्रण', description:'Service areas और उपलब्ध service switches.' },
  { key:'tourism_management', label:'Tourism Management', hindi:'पर्यटन प्रबंधन', description:'Tour Packages और Tourism Destinations.' },
  { key:'reports', label:'Reports & Analytics', hindi:'रिपोर्ट और विश्लेषण', description:'Admin reports और OTP verification report.' },
  { key:'finance', label:'Finance Management', hindi:'वित्त प्रबंधन', description:'Partner finance, payout और payment workflows.' },
  { key:'payment_reports', label:'Payment Reports', hindi:'भुगतान रिपोर्ट', description:'Payment reporting access जहाँ लागू हो.' }
];

const parseLocalTravelDateTime = (dateValue, timeValue) => {
  // Accept ISO (YYYY-MM-DD) and Indian display dates (DD/MM/YYYY or DD-MM-YYYY).
  // Do not pass DD/MM/YYYY to Date(string), because JavaScript parsing is ambiguous.
  const rawDate = String(dateValue || '').trim();
  let year, month, day;
  let match = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(rawDate);
  if (match) {
    [, year, month, day] = match;
  } else {
    match = /^(\d{1,2})[\/-](\d{1,2})[\/-](\d{4})$/.exec(rawDate);
    if (!match) return null;
    [, day, month, year] = match;
  }
  year = Number(year); month = Number(month); day = Number(day);
  const check = new Date(year, month - 1, day);
  if (check.getFullYear() !== year || check.getMonth() !== month - 1 || check.getDate() !== day) return null;
  const tm = /^(\d{1,2})(?::(\d{2}))?(?:\s*(AM|PM))?$/i.exec(String(timeValue || '').trim());
  if (!tm) return null;
  let hour = Number(tm[1]); const minute = Number(tm[2] || 0); const meridiem = (tm[3] || '').toUpperCase();
  if (minute > 59 || hour > 23 || (meridiem && (hour < 1 || hour > 12))) return null;
  if (meridiem) hour = (hour % 12) + (meridiem === 'PM' ? 12 : 0);
  check.setHours(hour, minute, 0, 0);
  return Number.isFinite(check.getTime()) ? check : null;
};

const openNativeDateTimePicker = async (field, currentValue, isDate, update) => {
  // Load the Android native picker only when the user opens it. This keeps
  // native-module initialization out of the app's cold-start path.
  const { DateTimePickerAndroid } = await import('@react-native-community/datetimepicker');
  const raw = String(currentValue || '');
  let initial = new Date();
  if (isDate) {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(raw);
    if (m) initial = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12, 0, 0);
  } else {
    const m = /^(\d{1,2}):(\d{2})$/.exec(raw);
    if (m) initial = new Date(2000, 0, 1, Number(m[1]), Number(m[2]), 0);
  }
  const pad = n => String(n).padStart(2, '0');
  DateTimePickerAndroid.open({
    value: initial,
    mode: isDate ? 'date' : 'time',
    display: isDate ? 'calendar' : 'clock',
    is24Hour: true,
    onChange: (event, selected) => {
      if (event?.type !== 'set' || !selected) return;
      const next = isDate
        ? String(selected.getFullYear()) + '-' + pad(selected.getMonth() + 1) + '-' + pad(selected.getDate())
        : pad(selected.getHours()) + ':' + pad(selected.getMinutes());
      update(field, next);
    }
  });
};

const extractRcOcrFields = (rawText) => {
  const text = String(rawText || '').toUpperCase().replace(/[|]/g, 'I').replace(/\s+/g, ' ');
  const registration = text.match(/\b[A-Z]{2}\s*\d{1,2}\s*[A-Z]{1,3}\s*\d{1,4}\b/);
  const capacity = text.match(/(?:SEATING\s*CAPACITY|SITTING\s*CAPACITY|PASSENGER\s*CAPACITY|NO\.?\s*OF\s*SEATS|SEATS?)\s*[:\-]?\s*(\d{1,2})/i);
  const registrationNumber = registration ? registration[0].replace(/\s+/g, '') : null;
  const passengerCapacity = capacity ? Number(capacity[1]) : null;
  return {
    registrationNumber: registrationNumber && /^[A-Z]{2}\d{1,2}[A-Z]{1,3}\d{1,4}$/.test(registrationNumber) ? registrationNumber : null,
    passengerCapacity: Number.isInteger(passengerCapacity) && passengerCapacity >= 1 && passengerCapacity <= 20 ? passengerCapacity : null
  };
};

const isValidHotelCalendarDate = (value) => {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(value || ''));
  if (!match) return false;
  const year = Number(match[1]); const month = Number(match[2]); const day = Number(match[3]);
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day;
};

const words = {
  hi: {
    title: 'देवभूमि सफर',
    tagline: 'उत्तराखंड की यात्रा, अब आसान',
    choose: 'अपना पैनल चुनें',
    customer: 'ग्राहक पैनल',
    driver: 'ड्राइवर पैनल',
    hotel: 'होटल मालिक पैनल',
    vehicle_owner: 'कार / वाहन मालिक पैनल',
    vehicleOwnerReview: 'वाहन मालिक सत्यापन',
    hotelLocation: 'होटल का पता बदलें', hotelPhotos: 'होटल की फोटो', hotelDocuments: 'होटल के दस्तावेज़',
    admin: 'एडमिन पैनल',
    adminUsers: 'ऑपरेटर प्रबंधन', auditLogs: 'ऑडिट लॉग', rules: 'पार्टनर नियमावली प्रबंधन', safety: 'SOS और सुरक्षा केंद्र', documentExpiry: 'दस्तावेज़ Expiry अलर्ट', sharingBookings: 'शेयरिंग टैक्सी बुकिंग', driverManagement: 'ड्राइवर प्रबंधन', hotelManagement: 'होटल / होमस्टे प्रबंधन', vehicleManagement: 'वाहन / स्कूटी / बाइक प्रबंधन',
    taxi: 'टैक्सी बुकिंग',
    local: 'लोकल टैक्सी',
    outstation: 'आउटस्टेशन टैक्सी',
    personal: 'पर्सनल टैक्सी',
    sharing: 'शेयरिंग टैक्सी',
    hotelService: 'होटल और होमस्टे',
    tour: 'टूर पैकेज', tourismExplorer: 'पर्यटन स्थल खोजें',
    parcel: 'पार्सल सेवा', parcelBookings: 'पार्सल बुकिंग प्रबंधन',
    parcelHandover: 'पार्सल देने / लेने का OTP', history: 'बुकिंग हिस्ट्री', adminMessages: 'मैसेज सेंटर', notifications: 'सूचनाएँ / Notifications',
    supportInbox: 'Help & Support संदेश', support: 'सहायता और शिकायत', subscription: 'ड्राइवर सब्सक्रिप्शन', subscriptionPayments: 'सब्सक्रिप्शन पेमेंट जाँच',
    profile: 'मेरी प्रोफाइल',
    register: 'रजिस्ट्रेशन',
    addVehicle: 'अपना वाहन जोड़ें', driverVehicles: 'मेरे वाहन', adminReplacementDrivers: 'Replacement Driver मंजूरी', serviceAreasDriver: 'मेरे सेवा क्षेत्र',
    publishTrip: 'शेयरिंग ट्रिप डालें',
    publishPersonalRoute: 'पर्सनल आउटस्टेशन रूट / समय डालें',
    rides: 'राइड रिक्वेस्ट', parcelRides: 'पार्सल डिलीवरी',
    earnings: 'कमाई और भुगतान',
    documents: 'डॉक्यूमेंट',
    rooms: 'कमरे और किराया',
    availability: 'कमरे की उपलब्धता',
    bookings: 'बुकिंग प्रबंधन',
    dashboard: 'एडमिन डैशबोर्ड',
    approvals: 'ड्राइवर और होटल अप्रूवल',
    hotelPhotoReview: 'होटल फोटो मंजूरी', hotelDocumentReview: 'होटल दस्तावेज़ जाँच', driverDocumentReview: 'ड्राइवर दस्तावेज़ जाँच', driverVehicleReview: 'ड्राइवर वाहन जाँच', seatLayouts: 'Sharing सीट लेआउट',
    fares: 'लोकल किराया नियम',
    routeFares: 'Driver Route Monitor / ड्राइवर रूट निगरानी',
    users: 'यूजर प्रबंधन',
    ads: 'विज्ञापन प्रबंधन', aiAds: 'AI विज्ञापन स्टूडियो', tourismDestinations: 'पर्यटन स्थल प्रबंधन', serviceAreas: 'सेवा क्षेत्र प्रबंधन', district: 'जिला', locality: 'स्थानीय क्षेत्र', terrain: 'क्षेत्र प्रकार चुनें (Hilly/Plain)', area_type: 'क्षेत्र का प्रकार (hilly/plain)', vehicle_category: 'वाहन श्रेणी', base_fare: 'बेस किराया', minimum_fare: 'न्यूनतम किराया', per_km: 'प्रति किलोमीटर किराया', waiting_rate: 'प्रतीक्षा शुल्क', night_rate: 'रात्रि शुल्क', active_from: 'लागू होने की तारीख/समय', title: 'विज्ञापन शीर्षक', advertiser_type: 'विज्ञापनदाता प्रकार', image_path: 'इमेज स्टोरेज पाथ', start_at: 'शुरू होने की तारीख/समय', end_at: 'समाप्ति की तारीख/समय',
    reports: 'रिपोर्ट और कमाई', complaints: 'शिकायतें',
    serviceControls: 'सेवा चालू / बंद करें', settings: 'सेटिंग', partnerSubscriptions: 'सदस्यता प्रबंधन', financialManagement: 'वित्तीय प्रबंधन', paymentGateway: 'पेमेंट गेटवे सेटिंग्स', gateway_merchant_id: 'Merchant ID', gateway_key_id: 'Public Key ID / Key ID', gateway_notes: 'Admin Notes', finance_partner_user_id: 'Penalty Partner User ID', finance_penalty_amount: 'Penalty राशि (₹)', finance_penalty_reason: 'Penalty का कारण',
    name: 'पूरा नाम', business_name:'व्यवसाय / एजेंसी का नाम', legal_name:'कानूनी नाम (यदि अलग हो)', business_address:'व्यवसाय का पूरा पता', district:'जिला', pincode:'PIN Code', contact_phone:'संपर्क मोबाइल', contact_email:'ईमेल', website:'वेबसाइट', tourism_certificate_number:'उत्तराखंड पर्यटन पंजीकरण प्रमाणपत्र नंबर',
    mobile: 'मोबाइल नंबर',
    sender_name: 'भेजने वाले का नाम', sender_mobile: 'भेजने वाले का मोबाइल (10 अंक)', receiver_name: 'प्राप्तकर्ता का नाम', receiver_mobile: 'प्राप्तकर्ता का मोबाइल (10 अंक)', parcel_description: 'पार्सल का विवरण / सामान क्या है', parcel_weight: 'वजन (KG)', parcel_size: 'अतिरिक्त आकार / पैकिंग विवरण (वैकल्पिक)',
    pickup: 'पिकअप स्थान',
    home_pickup_address: 'Home Pickup का पूरा पता',
    drop: 'ड्रॉप स्थान',
    date: 'यात्रा की तारीख',
    time: 'यात्रा का समय',
    distance_km: 'अनुमानित दूरी (KM) — केवल provisional estimate',
    vehicle: 'वाहन का प्रकार',
    message: 'अतिरिक्त जानकारी',
    submit: 'सबमिट करें',
    back: '← वापस जाएँ',
    language: 'English',
    welcome: 'आपका स्वागत है',
    save: 'सेव करें',
    status: 'बुकिंग स्थिति',
    price: 'किराया',
    address: 'पता', vehicle: 'वाहन श्रेणी', registration_number: 'वाहन नंबर', seats: 'RC के अनुसार Passenger Seats (Driver Seat छोड़कर)', vehicle_company: 'वाहन कंपनी', vehicle_model: 'वाहन मॉडल', plain_rate_per_km: 'मैदानी क्षेत्र किराया प्रति KM (₹)', hill_rate_per_km: 'पहाड़ी क्षेत्र किराया प्रति KM (₹)', waiting_rate_per_hour: 'प्रति घंटे Waiting Charge (₹)', fuel_type: 'ईंधन का प्रकार', facilities: 'वाहन सुविधाएँ (कॉमा से अलग लिखें)', total_route_fare: 'पूरी गाड़ी का कुल रूट किराया (₹)', room_type: 'कमरे का प्रकार', total_inventory: 'कुल कमरे', price_per_night: 'प्रति रात किराया', hotel_id: 'होटल ID',
    emergency: 'आपातकालीन सहायता',
    coming: 'यह सुविधा अगले चरण में जोड़ी जाएगी।',
    tour1: 'चार धाम यात्रा',
    tour2: 'केदारनाथ यात्रा',
    tour3: 'बद्रीनाथ यात्रा',
    tour4: 'गंगोत्री और यमुनोत्री',
    tour5: 'लोकल उत्तराखंड टूर',
    tour6: 'कस्टम टूर पैकेज',
    select: 'चुनें',
    logout: 'मुख्य पेज पर जाएँ',
    operator: 'ऑपरेटर पैनल',
    owner: 'ओनर पैनल'
  },
  en: {
    title: 'DEVBOOMI SAFAR',
    tagline: 'Your Uttarakhand journey made easy',
    choose: 'Choose Your Panel',
    customer: 'Customer Panel',
    driver: 'Driver Panel',
    hotel: 'Hotel Owner Panel',
    vehicle_owner: 'Car / Vehicle Owner Panel',
    vehicleOwnerReview: 'Vehicle Owner Verification',
    hotelLocation: 'Update Hotel Address', hotelPhotos: 'Hotel Photos', hotelDocuments: 'Hotel Documents',
    admin: 'Admin Panel',
    adminUsers: 'Operator Management', auditLogs: 'Audit Logs', rules: 'Partner Rules Management', safety: 'SOS & Safety Center', documentExpiry: 'Document Expiry Alerts', sharingBookings: 'Sharing Taxi Bookings', driverManagement: 'Driver Management', hotelManagement: 'Hotel / Homestay Management', vehicleManagement: 'Vehicle / Scooter / Bike Management',
    taxi: 'Taxi Booking',
    local: 'Local Taxi',
    outstation: 'Outstation Taxi',
    personal: 'Personal Taxi',
    sharing: 'Sharing Taxi',
    hotelService: 'Hotel & Homestay',
    tour: 'Tour Packages', tourismExplorer: 'Explore Destinations',
    parcel: 'Parcel Service', parcelBookings: 'Parcel Booking Management',
    parcelHandover: 'Parcel handover OTP', history: 'Booking History', adminMessages: 'Message Center', notifications: 'Notifications',
    support: 'Help & Complaints', subscription: 'Driver Subscription', subscriptionPayments: 'Subscription Payment Review',
    profile: 'My Profile',
    register: 'Registration',
    addVehicle: 'Add Vehicle', driverVehicles: 'My Vehicles', serviceAreasDriver: 'My Service Areas',
    publishTrip: 'Publish Sharing Trip',
    publishPersonalRoute: 'Publish Personal Outstation Route',
    rides: 'Ride Requests',
    earnings: 'Earnings & Payments',
    documents: 'Documents',
    rooms: 'Rooms & Rates',
    availability: 'Room Availability',
    bookings: 'Manage Bookings',
    dashboard: 'Admin Dashboard',
    approvals: 'Driver & Hotel Approvals',
    hotelPhotoReview: 'Hotel Photo Review', hotelDocumentReview: 'Hotel Document Review', driverDocumentReview: 'Driver Document Review', driverVehicleReview: 'Driver Vehicle Review', seatLayouts: 'Sharing Seat Layouts',
    fares: 'Local Fare Rules',
    routeFares: 'Driver Route Monitor',
    users: 'User Management',
    ads: 'Advertisement Management', aiAds: 'AI Advertisement Studio', serviceAreas: 'Service Area Management', district: 'District', locality: 'Locality', terrain: 'Terrain (Hilly/Plain)', area_type: 'Area Type (hilly/plain)', vehicle_category: 'Vehicle Category', base_fare: 'Base Fare', minimum_fare: 'Minimum Fare', per_km: 'Per KM Rate', waiting_rate: 'Waiting Rate', night_rate: 'Night Rate', active_from: 'Effective Date/Time', title: 'Advertisement Title', advertiser_type: 'Advertiser Type', image_path: 'Image Storage Path', start_at: 'Start Date/Time', end_at: 'End Date/Time',
    reports: 'Reports & Revenue', complaints: 'Complaints',
    serviceControls: 'Service ON / OFF', settings: 'Settings', partnerSubscriptions: 'Subscription Management', financialManagement: 'Financial Management', paymentGateway: 'Payment Gateway Settings', gateway_merchant_id: 'Merchant ID', gateway_key_id: 'Public Key ID / Key ID', gateway_notes: 'Admin Notes', finance_partner_user_id: 'Penalty Partner User ID', finance_penalty_amount: 'Penalty Amount (₹)', finance_penalty_reason: 'Penalty Reason',
    name: 'Full Name', business_name:'Business / Agency Name', legal_name:'Legal Name (if different)', business_address:'Full Business Address', district:'District', pincode:'PIN Code', contact_phone:'Contact Mobile', contact_email:'Email', website:'Website', tourism_certificate_number:'Uttarakhand Tourism Registration Certificate No.',
    mobile: 'Mobile Number',
    sender_name: 'Sender Name', sender_mobile: 'Sender Mobile (10 digits)', receiver_name: 'Receiver Name', receiver_mobile: 'Receiver Mobile (10 digits)', parcel_description: 'Parcel Description / Contents', parcel_weight: 'Weight (KG)', parcel_size: 'Additional size / packing details (optional)',
    pickup: 'Pickup Location',
    home_pickup_address: 'Full Home Pickup Address',
    drop: 'Drop Location',
    date: 'Travel Date',
    time: 'Travel Time',
    distance_km: 'Approx. distance (KM) — provisional estimate only',
    vehicle: 'Vehicle Type',
    message: 'Additional information',
    submit: 'Submit',
    back: '← Go Back',
    language: 'हिंदी',
    welcome: 'Welcome',
    save: 'Save',
    status: 'Booking Status',
    price: 'Fare',
    address: 'Address', vehicle: 'Vehicle Category', registration_number: 'Vehicle Registration', seats: 'Passenger Seats as per RC (excluding driver seat)', vehicle_company: 'Vehicle Company', vehicle_model: 'Vehicle Model', plain_rate_per_km: 'Plain Area Rate per KM (₹)', hill_rate_per_km: 'Hill Area Rate per KM (₹)', waiting_rate_per_hour: 'Waiting Charge per Hour (₹)', fuel_type: 'Fuel Type', plain_rate_per_km: 'Plain Area Rate per KM (₹)', hill_rate_per_km: 'Hill Area Rate per KM (₹)', waiting_rate_per_hour: 'Waiting Charge per Hour (₹)', facilities: 'Vehicle Facilities (comma separated)', total_route_fare: 'Total Route Fare for the Whole Vehicle (₹)', room_type: 'Room Type', total_inventory: 'Total Rooms', price_per_night: 'Price per Night', hotel_id: 'Hotel ID',
    emergency: 'Emergency Help',
    coming: 'This feature will be added in the next stage.',
    tour1: 'Char Dham Yatra',
    tour2: 'Kedarnath Yatra',
    tour3: 'Badrinath Yatra',
    tour4: 'Gangotri & Yamunotri',
    tour5: 'Uttarakhand Local Tour',
    tour6: 'Custom Tour Package',
    select: 'Select',
    logout: 'Go to Home',
    operator: 'Operator Panel',
    owner: 'Owner Panel'
  }
};

const ADMIN_MENU_GROUPS = [
  { title: '📊  डैशबोर्ड / Overview', keys: ['dashboard'] },
  { title: '🚕  ड्राइवर प्रबंधन / Driver Management', keys: ['approvals','driverManagement','vehicleManagement','driverDocumentReview','driverVehicleReview','vehicleOwnerReview','seatLayouts','documentExpiry'] },
  { title: '📖  बुकिंग प्रबंधन / Booking Management', keys: ['bookings','sharingBookings'] },
  { title: '💵  किराया और सेवा क्षेत्र / Fare & Service Areas', keys: ['fares','routeFares','serviceAreas','serviceControls'] },
  { title: '💰  पैसा और भुगतान / Finance & Payments', keys: ['financialManagement','paymentGateway','partnerSubscriptions','subscriptionPayments'] },
  { title: '📦  पार्सल प्रबंधन / Parcel Management', keys: ['parcelBookings'] },
  { title: '🏨  होटल प्रबंधन / Hotel Management', keys: ['hotelManagement','hotelPhotoReview','hotelDocumentReview'] },
  { title: '🏔️  पर्यटन प्रबंधन / Tourism Management', keys: ['tourPackages','tourismDestinations'] },
  { title: '👥  यूजर और अधिकार / Users & Access', keys: ['users','adminUsers'] },
  { title: '🛡️  सुरक्षा और सहायता / Safety & Support', keys: ['auditLogs','safety','complaints','supportInbox'] },
  { title: '📢  विज्ञापन और संदेश / Ads & Communication', keys: ['ads','aiAds','adminMessages','notifications'] },
  { title: '📈  रिपोर्ट और सेटिंग / Reports & Settings', keys: ['reports','rules','settings'] }
];

const menu = {
  customer: ['taxi', 'tour', 'parcel', 'parcelHandover', 'history', 'notifications', 'supportInbox', 'support', 'profile'],
  vehicle_owner: [],
  driver: ['register', 'driverVehicles', 'addVehicle', 'serviceAreasDriver', 'publishTrip', 'publishPersonalRoute', 'documents', 'subscription', 'rides', 'parcelRides', 'earnings', 'notifications', 'supportInbox', 'support'],
  hotel: ['register', 'hotelLocation', 'rooms', 'availability', 'hotelPhotos', 'hotelDocuments', 'bookings', 'earnings', 'supportChat', 'supportInbox', 'notifications', 'support', 'profile'],
  admin: ADMIN_MENU_GROUPS.flatMap(group => group.keys)
};

const icons = { adminMessages: '📩', notifications: '🔔', auditLogs: '🧾',
  taxi: '🚕', local: '🚖', outstation: '🚙',
  hotelLocation: '📍', hotelService: '🏨', tour: '🏔️', tourismExplorer: '🗺️', parcel: '📦',
  parcelHandover: '🔐', history: '📋', support: '☎️', profile: '👤',
  register: '📝', documents: '📄', rides: '🚘',
  earnings: '💰', rooms: '🛏️', availability: '📅',
  bookings: '📖', hotelPhotos: '🖼️', hotelDocuments: '📄', approvals: '✅', hotelPhotoReview: '🖼️', hotelDocumentReview: '📄', driverDocumentReview: '🚘', driverVehicleReview: '🚗', seatLayouts: '💺', vehicleOwnerReview: '🪪', fares: '💵', routeFares: '🛣️',
  dashboard: '📊', users: '👥', ads: '📢', aiAds: '✨', reports: '📈',
  paymentGateway: '💳', subscription: '🪪', subscriptionPayments: '💳', settings: '⚙️', serviceControls: '🔌', personal: '🚗', sharing: '🚐', serviceAreasDriver: '📍', supportChat: '💬', supportInbox: '🛟', adminUsers: '🧑‍💼', serviceAreas: '📍', tourPackages: '🏔️', tourismDestinations: '🗺️', parcelBookings: '📦'
};

export default function App() {
  const [lang, setLang] = useState('hi');
  const [page, setPage] = useState('home');
  const [role, setRole] = useState('customer');
  const premiumActive = role !== 'admin' && page !== 'adminSecret';
  const styles = premiumActive ? premiumTravelStyles : legacyStyles;
  const [adminSecretCode, setAdminSecretCode] = useState('');
  const [adminTestEmail, setAdminTestEmail] = useState('');
  const [adminTestPassword, setAdminTestPassword] = useState('');
  const adminLogoTapRef = useRef({ count: 0, lastAt: 0 });
  const [form, setForm] = useState({});
  const [dateTimePicker, setDateTimePicker] = useState(null);
  const [calendarMonth, setCalendarMonth] = useState(new Date(new Date().getFullYear(), new Date().getMonth(), 1));
  const [pickerHour, setPickerHour] = useState(10);
  const [pickerMinute, setPickerMinute] = useState(0);
  const [pickerPeriod, setPickerPeriod] = useState('AM');
  const [locationSuggestions, setLocationSuggestions] = useState([]);
  const locationSearchTimer = useRef(null);
  const locationSearchSequence = useRef(0);
  const pickupRequestRevision = useRef(0);
  const [activeLocationField, setActiveLocationField] = useState(null);
  useEffect(()=>{
    pickupRequestRevision.current++;
    locationSearchSequence.current++;
    if(locationSearchTimer.current) clearTimeout(locationSearchTimer.current);
    setLocationSuggestions([]);
    setActiveLocationField(null);
    return ()=>{
      pickupRequestRevision.current++;
      locationSearchSequence.current++;
      if(locationSearchTimer.current) clearTimeout(locationSearchTimer.current);
    };
  },[page,role]);
  const [taxiFarePreview, setTaxiFarePreview] = useState(null);
  const [taxiFarePreviewStatus, setTaxiFarePreviewStatus] = useState('');
  const farePreviewTimer = useRef(null);
  const mainScrollRef = useRef(null);
  // Reset old Home scroll position on public booking navigation, never during input editing.
  useEffect(() => {
    if (!['outstation','personal','sharing','sharingSearch','parcel'].includes(page)) return undefined;
    const frame = requestAnimationFrame(() => mainScrollRef.current?.scrollTo({ y:0, animated:false }));
    return () => cancelAnimationFrame(frame);
  }, [page]);
  const stableAndroidKeyboard = Platform.OS === 'android';
  const inputFocus = useDriverFocusController(mainScrollRef, stableAndroidKeyboard, `${role}:${page}`);
  const [records, setRecords] = useState([]);
  const [sessionUser, setSessionUser] = useState(null);
  const [launchCommerceSettings,setLaunchCommerceSettings]=useState(null);
  const [insuranceTargetDraft,setInsuranceTargetDraft]=useState('');
  useEffect(()=>{
    let live=true;
    setLaunchCommerceSettings(null);
    if(sessionUser?.id&&['personal','sharingSearch','faresList'].includes(page)){
      getLaunchCommerceSettings().then(value=>{if(live){setLaunchCommerceSettings(value);setInsuranceTargetDraft(String(value?.insurance_target_inr||''));}}).catch(()=>{});
    }
    return()=>{live=false;};
  },[page,sessionUser?.id]);

  const localEmergency = useLocalEmergencyAlarm({ role, userId:sessionUser?.id, demo:page==='demoMode', lang });
  const emergencyRequests = useRef(new Set());
  const emergencyIdentity = useRef(null);
  emergencyIdentity.current = sessionUser?.id || null;
  const [otpSent, setOtpSent] = useState(false);
  const [loginChallenge, setLoginChallenge] = useState(null);
  const loginRequestRef = useRef(false);
  const [otpCooldown, setOtpCooldown] = useState(0);
  const [busy, setBusy] = useState(false);
  const [tourPackages, setTourPackages] = useState([]);
  const [charDhamRates, setCharDhamRates] = useState([]);
  const [adminCharDhamBookings, setAdminCharDhamBookings] = useState([]);
  const [myCharDhamBookings, setMyCharDhamBookings] = useState([]);
  const [charDhamEligibleDrivers, setCharDhamEligibleDrivers] = useState([]);
  const [charDhamAdminLoadError, setCharDhamAdminLoadError] = useState('');
  const [driverCharDhamBookings, setDriverCharDhamBookings] = useState([]);
  const [tourismDestinations, setTourismDestinations] = useState([]);
  const [selectedTourismDestination, setSelectedTourismDestination] = useState(null);
  const [tourismSearch, setTourismSearch] = useState('');
  const [tourismMandal, setTourismMandal] = useState('all');
  const [tourismDistrict, setTourismDistrict] = useState('all');
  const [tourismCategory, setTourismCategory] = useState('all');
  const [remoteItems, setRemoteItems] = useState([]);
  const [sharingSeatTrip, setSharingSeatTrip] = useState(null);
  const [sharingReturnSeatMap,setSharingReturnSeatMap]=useState([]);
  const [sharingReturnSeatCodes,setSharingReturnSeatCodes]=useState([]);
  const [sharingSeatMap, setSharingSeatMap] = useState([]);
  const [adminSharingPassengerRows, setAdminSharingPassengerRows] = useState([]);
  const [mySharingPassengerInsuranceRows, setMySharingPassengerInsuranceRows] = useState([]);
  useEffect(() => {
    const tripId = sharingSeatTrip?.id;
    if (!tripId || !supabase) return undefined;
    const channel = supabase.channel(`sharing-seat-inventory-${tripId}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'sharing_trip_seat_inventory', filter: `trip_id=eq.${tripId}` }, async () => {
        try { const rows = await getSharingTripSeatMap(tripId); setSharingSeatMap(rows || []); setSharingSelectedSeatCodes(current => current.filter(code => (rows || []).some(seat => String(seat.seat_code || seat.seatCode || '') === code && String(seat.seat_status || seat.status || '') === 'available'))); }
        catch (error) { console.warn('Sharing seat refresh failed:', error?.message || error); }
      })
      .subscribe();
    return () => { supabase.removeChannel(channel); };
  }, [sharingSeatTrip?.id]);
  const [sharingSelectedSeatCodes, setSharingSelectedSeatCodes] = useState([]);
  const [sharingPassengerDetails, setSharingPassengerDetails] = useState({});
  const [authPhone, setAuthPhone] = useState('');
  const [authCode, setAuthCode] = useState('');
  const [ownedVehicles, setOwnedVehicles] = useState([]);
  const [replacementPhone, setReplacementPhone] = useState('');
  const [replacementCandidates, setReplacementCandidates] = useState([]);
  const [replacementChanges, setReplacementChanges] = useState([]);
  const [adminReplacementChanges, setAdminReplacementChanges] = useState([]);
  const [replacementVehicleId, setReplacementVehicleId] = useState('');
  const [replacementReason, setReplacementReason] = useState('');
  const [replacementStart, setReplacementStart] = useState('');
  const [replacementEnd, setReplacementEnd] = useState('');
  const [driverProfile, setDriverProfile] = useState(null);
  const [driverOnline, setDriverOnline] = useState(false);
  const [driverDispatchStats, setDriverDispatchStats] = useState(null);
  const [dispatchNow, setDispatchNow] = useState(Date.now());
  const lastNotifiedLocalOfferRef = useRef(null);
  const [autoRouteStatus, setAutoRouteStatus] = useState('');

  // Fill Pickup from GPS when a taxi booking screen opens; keep it editable.
  useEffect(() => {
    let active = true;
    if (!['local', 'personal', 'sharingSearch', 'publishTrip', 'publishPersonalRoute'].includes(page) || String(form.pickup || '').trim()) return () => { active = false; };
    const revision=++pickupRequestRevision.current;
    // Automatic GPS is only silent with previously granted permission. The
    // explicit current-location button still requests permission on demand.
    Location.getForegroundPermissionsAsync().then(permission=>{
      if(!active||revision!==pickupRequestRevision.current||!permission.granted)return null;
      return getCurrentPickupAddress();
    }).then(location => {
      if (!active || !location || revision!==pickupRequestRevision.current) return;
      setForm(old => {
        if (revision!==pickupRequestRevision.current || String(old.pickup||'').trim()) return old;
        return { ...old, pickup: location.address, pickup_latitude: String(location.latitude), pickup_longitude: String(location.longitude), pickup_place_id:'' };
      });
    }).catch(error => { if (active&&revision===pickupRequestRevision.current) setAutoRouteStatus(error?.message || 'GPS location उपलब्ध नहीं है। Pickup manually भरें।'); });
    return () => { active = false; };
  }, [page]);

  // Quietly refresh road distance after Pickup, Drop or either of the two Stops changes.
  useEffect(() => {
    let active = true;
    if (!['local', 'personal', 'sharingSearch', 'publishTrip', 'publishPersonalRoute'].includes(page) || !String(form.pickup || '').trim() || !String(form.drop || '').trim()) {
      setAutoRouteStatus('');
      return () => { active = false; };
    }
    const timer = setTimeout(async () => {
      try {
        setAutoRouteStatus(lang === 'hi' ? 'Route दूरी निकाली जा रही है…' : 'Updating route…');
        const stops = page === 'personal' ? (form.stops || []).filter(x => String(x.address || '').trim()).slice(0, 2) : [];
        const route = await getDrivingRoute(form.pickup, form.drop, {
          pickup_latitude: form.pickup_latitude, pickup_longitude: form.pickup_longitude,
          drop_latitude: form.drop_latitude, drop_longitude: form.drop_longitude,
          pickup_place_id: form.pickup_place_id, drop_place_id: form.drop_place_id
        }, lang, stops);
        if (!active) return;
        setForm(old => ({ ...old, distance_km: String(route.distanceKm), route_duration: route.durationText || '', route_duration_minutes: Number(route.durationMinutes || 0), route_provider: route.provider, route_geometry: route.routeGeometry || [], route_origin_point: route.originPoint || null, route_destination_point: route.destinationPoint || null, route_stop_points: Array.isArray(route.stops) ? route.stops : [], route_updated_at: Date.now() }));
        setAutoRouteStatus(`${route.distanceText || `${route.distanceKm} km`}${route.durationText ? ` · ${route.durationText}` : ''} · ${route.provider === 'openrouteservice' ? 'Free ORS' : 'Google Maps'}`);
      } catch (error) {
        if (active) setAutoRouteStatus(error?.message || (lang === 'hi' ? 'Route अभी उपलब्ध नहीं है।' : 'Route is not available yet.'));
      }
    }, 900);
    return () => { active = false; clearTimeout(timer); };
  }, [page, form.pickup, form.drop, form.pickup_latitude, form.pickup_longitude, form.drop_latitude, form.drop_longitude, form.pickup_place_id, form.drop_place_id, JSON.stringify(form.stops || []), lang]);

  // Show a server-calculated fare estimate before the customer submits the booking.
  useEffect(() => {
    let active = true;
    if (farePreviewTimer.current) clearTimeout(farePreviewTimer.current);
    setTaxiFarePreview(null);
    if (!['local', 'personal'].includes(page) || !sessionUser || !form.vehicle || !form.pickup || !Number(form.distance_km) || !['google_maps', 'openrouteservice'].includes(form.route_provider)) {
      setTaxiFarePreviewStatus('');
      return () => { active = false; };
    }
    const scheduled = page === 'local' ? new Date() : parseLocalTravelDateTime(form.date, form.time);
    if (!scheduled) {
      setTaxiFarePreviewStatus(lang === 'hi' ? 'किराया देखने के लिए Outstation Personal की तारीख और समय भरें।' : 'Enter the Outstation Personal travel date and time to see the fare.');
      return () => { active = false; };
    }
    setTaxiFarePreviewStatus(lang === 'hi' ? 'किराया निकाला जा रहा है…' : 'Calculating fare…');
    farePreviewTimer.current = setTimeout(async () => {
      try {
        const roundInput = page==='personal' && form.trip_type==='round' ? personalRoundTripInput(form,scheduled,parseLocalTravelDateTime(form.return_date,form.return_time),lang) : null;
        const quote = roundInput ? {...await quotePersonalRoundTrip(roundInput),requestKey:roundTripQuoteKey(roundInput)} : page === 'personal' ? await quoteNearestDriverTaxiFare({ latitude: Number(form.pickup_latitude), longitude: Number(form.pickup_longitude), dropLatitude: Number(form.drop_latitude), dropLongitude: Number(form.drop_longitude), pickup: form.pickup, vehicleCategory: form.vehicle, distanceKm: Number(form.distance_km), scheduledAt: scheduled.toISOString(), terrain: 'auto' }) : await quoteLocalTaxiFareEstimate({ latitude:Number(form.pickup_latitude), longitude:Number(form.pickup_longitude), pickup:form.pickup, vehicleCategory:form.vehicle, distanceKm:Number(form.distance_km), scheduledAt:scheduled.toISOString() });
        if (!active) return;
        setTaxiFarePreview(quote);
        setTaxiFarePreviewStatus('');
      } catch (error) {
        if (!active) return;
        setTaxiFarePreviewStatus(error?.message || (lang === 'hi' ? 'अभी किराया उपलब्ध नहीं है।' : 'Fare estimate is unavailable.'));
      }
    }, 500);
    return () => { active = false; if (farePreviewTimer.current) clearTimeout(farePreviewTimer.current); };
  }, [page, sessionUser?.id, form.vehicle, form.pickup, form.pickup_latitude, form.pickup_longitude, form.distance_km, form.route_provider, form.date, form.time, form.trip_type, form.return_date, form.return_time, form.drop, form.drop_latitude, form.drop_longitude, form.pickup_place_id, form.drop_place_id, JSON.stringify(form.stops||[]), lang]);

  useEffect(() => {
    let active = true;
    getPlatformServiceSettings().then(rows => { if (active && Array.isArray(rows)) setPlatformServices(rows); })
      .catch(error => { console.warn('Platform service settings unavailable; customer services hidden until verified:', error?.message || error); if (active) setPlatformServices([]); });
    return () => { active = false; };
  }, []);

  useEffect(() => {
    let active = true;
    let refreshInFlight = false;
    const customerPages = ['home','panel','taxi','outstation','local','personal','sharing','hotelService','tour','parcel'];
    const refreshServices = async () => {
      if (refreshInFlight) return;
      refreshInFlight = true;
      try {
        const rows = await getPlatformServiceSettings();
        if (active && Array.isArray(rows)) setPlatformServices(previous => JSON.stringify(previous) === JSON.stringify(rows) ? previous : rows);
      } catch (error) {
        console.warn('Could not refresh customer service availability; hiding services until verified:', error?.message || error); if (active) setPlatformServices([]);
      } finally {
        refreshInFlight = false;
      }
    };
    if (role === 'customer' && customerPages.includes(page)) {
      refreshServices();
    }
    // Keep the public Home Page in sync if Admin changes a service while a
    // customer is already viewing it. The tap handler also re-checks on server.
    const timer = role === 'customer' && page === 'home'
      ? setInterval(refreshServices, 4000)
      : null;
    return () => {
      active = false;
      if (timer) clearInterval(timer);
    };
  }, [page, role]);

  useEffect(() => {
    if (otpCooldown <= 0) return undefined;
    const timer = setTimeout(() => setOtpCooldown((seconds) => Math.max(0, seconds - 1)), 1000);
    return () => clearTimeout(timer);
  }, [otpCooldown]);
  const [activeDriverRides, setActiveDriverRides] = useState([]);
  const [driverRideRefreshAt, setDriverRideRefreshAt] = useState(null);
  const [driverRideRefreshError, setDriverRideRefreshError] = useState('');
  const locationWatchers = useRef({});
  const [sharingLocationBookingIds, setSharingLocationBookingIds] = useState([]);
  const [trackingBookingId, setTrackingBookingId] = useState(null);
  const [trackingLocation, setTrackingLocation] = useState(null);
  const [trackingLocationError, setTrackingLocationError] = useState('');
  const [sharingPublicLinkTripId, setSharingPublicLinkTripId] = useState(null);
  const [adminLiveLocationBookingId, setAdminLiveLocationBookingId] = useState(null);
  const [adminLiveLocation, setAdminLiveLocation] = useState(null);
  const [adminLiveLocationError, setAdminLiveLocationError] = useState('');
  const [sharingDriverTrips, setSharingDriverTrips] = useState([]);
  const [pendingSharingRequests, setPendingSharingRequests] = useState([]);
  const [sharingHomePickupAdvances, setSharingHomePickupAdvances] = useState([]);
  const [pendingHomePickupRequests, setPendingHomePickupRequests] = useState([]);
  const [rideOtpSentBookings, setRideOtpSentBookings] = useState([]);
  const [driverParcelRows, setDriverParcelRows] = useState([]);
  const [parcelHandoverRows,setParcelHandoverRows]=useState([]);
  const [parcelHandoverCodes,setParcelHandoverCodes]=useState({});
  useEffect(()=>{
    if(page!=='parcelHandover'){if(Object.keys(parcelHandoverCodes).length)setParcelHandoverCodes({});return;}
    const entries=Object.entries(parcelHandoverCodes);
    if(!entries.length)return;
    const timer=setTimeout(()=>setParcelHandoverCodes(old=>Object.fromEntries(Object.entries(old).filter(([,x])=>x.expiresAt>Date.now()))),Math.max(10,Math.min(...entries.map(([,x])=>x.expiresAt))-Date.now()));
    return ()=>clearTimeout(timer);
  },[page,parcelHandoverCodes]);
  const [parcelProofPhotos, setParcelProofPhotos] = useState({});
  const [parcelSignaturePhotos, setParcelSignaturePhotos] = useState({});
  const [ownedHotels, setOwnedHotels] = useState([]);
  const [roleItems, setRoleItems] = useState([]);
  const [partnerFinancialHistory, setPartnerFinancialHistory] = useState({ ledger: [], payments: [] });
  const [hotelPhotoRows, setHotelPhotoRows] = useState([]);
  const [selectedHotelPhoto, setSelectedHotelPhoto] = useState(null);
  const [hotelPhotoPhase, setHotelPhotoPhase] = useState('');
  const hotelActionRef = useRef(false);
  useEffect(() => {
    const sub = BackHandler.addEventListener('hardwareBackPress', () => hotelActionRef.current);
    return () => sub.remove();
  }, []);
  const [selectedTourPackagePhoto, setSelectedTourPackagePhoto] = useState(null);
  const [selectedParcelPhoto, setSelectedParcelPhoto] = useState(null);
  const [selectedAdImage, setSelectedAdImage] = useState(null);
  const [selectedAdMedia, setSelectedAdMedia] = useState([]);
  const [activeAds, setActiveAds] = useState([]);
  // Track failed URLs individually so a broken gallery image can fall back to the primary poster image.
  const [posterImageFailures, setPosterImageFailures] = useState([]);
  const [platformAds, setPlatformAds] = useState([]);
  const [partnerAds, setPartnerAds] = useState([]);
  const [posterAdIndex, setPosterAdIndex] = useState(0);
  const [adMuted, setAdMuted] = useState(true);
  const adAudioPreference = useRef(null);
  useEffect(() => {
    const preference = createAdAudioPreference({ storage:AsyncStorage, onChange:setAdMuted,
      onError:()=>console.warn('Advertisement audio preference could not be saved or loaded.') });
    adAudioPreference.current = preference;
    void preference.load();
    return () => { preference.dispose(); adAudioPreference.current = null; };
  }, []);

  const [platformAdIndex, setPlatformAdIndex] = useState(0);
  const [partnerAdIndex, setPartnerAdIndex] = useState(0);
  const [adTickerViewportWidth, setAdTickerViewportWidth] = useState(Dimensions.get('window').width - 90);
  const [adTickerContentWidth, setAdTickerContentWidth] = useState(0);
  const adTickerAnim = useRef(new Animated.Value(0)).current;
  const [reduceMotion, setReduceMotion] = useState(false);
  useEffect(() => {
    let active = true;
    AccessibilityInfo.isReduceMotionEnabled().then(value => { if (active) setReduceMotion(Boolean(value)); }).catch(() => {});
    const listener = AccessibilityInfo.addEventListener('reduceMotionChanged', value => { if (active) setReduceMotion(Boolean(value)); });
    return () => { active = false; listener.remove(); };
  }, []);
  const [bottomTickerViewportWidth, setBottomTickerViewportWidth] = useState(0);
  const [bottomTickerContentWidth, setBottomTickerContentWidth] = useState(0);
  const bottomTickerAnim = useRef(new Animated.Value(0)).current;
  const [middleTickerViewportWidth, setMiddleTickerViewportWidth] = useState(0);
  const [middleTickerContentWidth, setMiddleTickerContentWidth] = useState(0);
  const middleTickerAnim = useRef(new Animated.Value(0)).current;
  const [notificationRows, setNotificationRows] = useState([]);
  const [notificationUnreadCount, setNotificationUnreadCount] = useState(0);
  const [sosMonitorRefreshKey, setSosMonitorRefreshKey] = useState(0);
  const [pushState, setPushState] = useState({ userId:null, status:'disabled' });
  const [adminMessageAudience, setAdminMessageAudience] = useState('all_drivers');
  const [adminMessagePhone, setAdminMessagePhone] = useState('');
  const [adminMessageTitle, setAdminMessageTitle] = useState('');
  const [adminMessageBody, setAdminMessageBody] = useState('');
  const adminMessageSendLock = useRef(false);
  const [securityDepositSettings, setSecurityDepositSettings] = useState(null);
  const [adminFinancialSummary, setAdminFinancialSummary] = useState([]);
  const [adminFinancialLedger, setAdminFinancialLedger] = useState([]);
  const [paymentGatewaySettings, setPaymentGatewaySettings] = useState(null);
  const [paymentTransactions, setPaymentTransactions] = useState([]);
  const [declarationRole, setDeclarationRole] = useState(null);
  const [declarationDoc, setDeclarationDoc] = useState(null);
  const [declarationReturnPage, setDeclarationReturnPage] = useState('panel');
  const [declarationAccepted, setDeclarationAccepted] = useState(false);
  const [declarationReadOnly, setDeclarationReadOnly] = useState(false);
  const [driverContactByBooking, setDriverContactByBooking] = useState({});
  const [hotelDocumentRows, setHotelDocumentRows] = useState([]);
  const [selectedHotelDocument, setSelectedHotelDocument] = useState(null);
  const [selectedDriverDocument, setSelectedDriverDocument] = useState(null);
  const [documentType, setDocumentType] = useState('license');
  const [driverDocumentExpiry, setDriverDocumentExpiry] = useState('');
  const [selectedVehicleDocumentId, setSelectedVehicleDocumentId] = useState('');
  const [chatThreads, setChatThreads] = useState([]);
  const [unifiedSupportThreads, setUnifiedSupportThreads] = useState([]);
  const [unifiedSupportSubject, setUnifiedSupportSubject] = useState('');
  const [unifiedSupportText, setUnifiedSupportText] = useState('');
  const [unifiedSupportThreadId, setUnifiedSupportThreadId] = useState(null);
  const [unifiedSupportMessages, setUnifiedSupportMessages] = useState([]);
  const [chatMessages, setChatMessages] = useState([]);
  const [chatThreadId, setChatThreadId] = useState(null);
  const [chatText, setChatText] = useState('');
  const [hotelBookingChatThreadId, setHotelBookingChatThreadId] = useState(null);
  const [hotelBookingChatSenderId, setHotelBookingChatSenderId] = useState(null);
  const hotelBookingChatUnsub = useRef(null);
  const [chatAttachment, setChatAttachment] = useState(null);
  const [roomInventoryRows, setRoomInventoryRows] = useState([]);
  const [hotelRoomCart, setHotelRoomCart] = useState([]);
  const [adminSummary, setAdminSummary] = useState(null);
  const [adminOtpReport, setAdminOtpReport] = useState(null);
  const [adminAnalytics, setAdminAnalytics] = useState(null);
  const [adminLocalTaxiDispatchStats, setAdminLocalTaxiDispatchStats] = useState([]);
  const [adminParcelOtpRows, setAdminParcelOtpRows] = useState([]);
  const [adminParcelOtpLoadError, setAdminParcelOtpLoadError] = useState('');
  const [adminVehicleCategoryFilter, setAdminVehicleCategoryFilter] = useState('all');
  const [adminVehicleSearch, setAdminVehicleSearch] = useState('');
  const [adminVehicleStatusFilter, setAdminVehicleStatusFilter] = useState('all');
  const [adminVehicleActiveFilter, setAdminVehicleActiveFilter] = useState('all');
  const [adminDriverSearch, setAdminDriverSearch] = useState('');
  const [adminDriverStatusFilter, setAdminDriverStatusFilter] = useState('all');
  const [adminDriverOnlineFilter, setAdminDriverOnlineFilter] = useState('all');
  const [adminHotelSearch, setAdminHotelSearch] = useState('');
  const [adminHotelStatusFilter, setAdminHotelStatusFilter] = useState('all');
  const [adminHotelCategoryFilter, setAdminHotelCategoryFilter] = useState('all');
  const [adminBookingSearch, setAdminBookingSearch] = useState('');
  const [adminBookingStatusFilter, setAdminBookingStatusFilter] = useState('all');
  const [adminCustomerStatusFilter, setAdminCustomerStatusFilter] = useState('all');
  const [analyticsFrom, setAnalyticsFrom] = useState('2026-12-18');
  const [analyticsTo, setAnalyticsTo] = useState('2026-12-19');
  const [operatorAccounts, setOperatorAccounts] = useState([]);
  const [adminAccess, setAdminAccess] = useState(null);
  const [adminAuditSearch, setAdminAuditSearch] = useState('');
  const [adminAuditCategory, setAdminAuditCategory] = useState('all');
  const [adminAuditPeriod, setAdminAuditPeriod] = useState('all');
  const [platformServices, setPlatformServices] = useState([
    { service_key:'hotel', enabled:true, customer_message:'' },
    { service_key:'tour_packages', enabled:true, customer_message:'' },
    { service_key:'local_taxi', enabled:false, customer_message:'टैक्सी सेवा अभी शुरू नहीं हुई है।' },
    { service_key:'outstation_taxi', enabled:false, customer_message:'टैक्सी सेवा अभी शुरू नहीं हुई है।' },
    { service_key:'sharing_taxi', enabled:false, customer_message:'शेयरिंग टैक्सी सेवा अभी शुरू नहीं हुई है।' },
    { service_key:'parcel', enabled:false, customer_message:'पार्सल सेवा अभी शुरू नहीं हुई है।' }
  ]);
  const [serviceAreaRows, setServiceAreaRows] = useState([]);
  const [selectedTerrainAreaIds, setSelectedTerrainAreaIds] = useState([]);
  const [serviceAreaSearch, setServiceAreaSearch] = useState('');
  const [pendingTerrainOnly, setPendingTerrainOnly] = useState(false);
  const [activeFareRuleCount, setActiveFareRuleCount] = useState(null);
  const [taxiSetupReadiness, setTaxiSetupReadiness] = useState(null);
  const [taxiSetupFareRules, setTaxiSetupFareRules] = useState([]);
  const [driverAreaRows, setDriverAreaRows] = useState([]);
  const [driverDocumentRows, setDriverDocumentRows] = useState([]);
  const [selectedDriverAreaIds, setSelectedDriverAreaIds] = useState([]);
  const [driverAreaSearch, setDriverAreaSearch] = useState('');
  const [driverAreaSelections, setDriverAreaSelections] = useState({});
  const [operatorPermissions, setOperatorPermissions] = useState(['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints']);
  const [driverSubscriptionData, setDriverSubscriptionData] = useState({ plans: [], subscription: null, payments: [] });
  const [adminSubscriptionPayments, setAdminSubscriptionPayments] = useState([]);
  const [adminPartnerSubscriptionPlans, setAdminPartnerSubscriptionPlans] = useState([]);
  const [adminPartnerSubscriptions, setAdminPartnerSubscriptions] = useState([]);
  const [adminPartnerSubscriptionSettings, setAdminPartnerSubscriptionSettings] = useState(null);
  const [adminPartnerSubscriptionType, setAdminPartnerSubscriptionType] = useState('driver');

  useEffect(() => () => { Object.values(locationWatchers.current).forEach(watcher => watcher?.remove?.()); }, []);

  useEffect(() => {
    let active = true;
    (async () => {
      try {
        const bookingId = await AsyncStorage.getItem(TAXI_BACKGROUND_BOOKING_KEY);
        const started = await Location.hasStartedLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK);
        if (active && bookingId && started) setSharingLocationBookingIds([bookingId]);
        if (active && (!bookingId || !started) && bookingId) await AsyncStorage.removeItem(TAXI_BACKGROUND_BOOKING_KEY);
      } catch (error) {
        console.warn('Could not restore background location status:', error?.message || error);
      }
    })();
    return () => { active = false; };
  }, []);

  useEffect(() => {
    let active = true;
    if (page !== 'home') return () => { active = false; };
    getActiveAdvertisements().then(rows => {
      if (!active) return;
      const all = (rows || []).slice(0, 50);
      const normalizeAdvertiserType = ad => String(ad?.advertiser_type || '').trim().toLowerCase();
      const normalizePlacement = ad => String(ad?.placement || '').trim().toLowerCase();
      // Show dedicated poster campaigns plus any ticker campaign that has an uploaded image;
      // the campaign text still remains in its own blue ticker.
      const posters = all.filter(ad => {
        const hasPosterImage = !!ad?.image_url || (Array.isArray(ad?.media) && ad.media.some(media => media?.media_url && (media.media_type === 'image' || String(media.mime_type || '').toLowerCase().startsWith('image/'))));
        // A partner/platform campaign with an uploaded poster image must also
        // appear in the poster carousel; its text remains in its own ticker.
        return normalizePlacement(ad) === 'poster' || hasPosterImage;
      }).slice(0, 20);
      // Placement is authoritative; advertiser labels are display metadata only.
      const platform = all.filter(ad => normalizePlacement(ad) === 'devbhoomi_ticker');
      const partners = all.filter(ad => normalizePlacement(ad) === 'partner_ticker');
      setActiveAds(posters);
      setPlatformAds(platform);
      setPartnerAds(partners);
      setPosterImageFailures([]);
      setPosterAdIndex(0);
      setPlatformAdIndex(0);
      setPartnerAdIndex(0);
    }).catch(error => console.warn('Advertisement feed unavailable:', error?.message || error));
    return () => { active = false; };
  }, [page]);

  // Reset image failures when the slide changes; one campaign must not affect another.
  useEffect(() => {
    setPosterImageFailures([]);
  }, [posterAdIndex]);

  useEffect(() => {
    const slideCount = activeAds.reduce((count, ad) => count + Math.max(1, (Array.isArray(ad.media) ? ad.media : []).filter(item => item.media_url && (item.media_type === 'image' || item.media_type === 'video' || /^(image|video)\//i.test(String(item.mime_type || '')))).length), 0);
    if (page !== 'home' || slideCount < 2) return undefined;
    const timer = setInterval(() => setPosterAdIndex(index => (index + 1) % slideCount), 20000);
    return () => clearInterval(timer);
  }, [page, activeAds]);

  useEffect(() => {
    if (page !== 'home' || platformAds.length < 2) return undefined;
    const timer = setInterval(() => setPlatformAdIndex(index => (index + 1) % platformAds.length), 20000);
    return () => clearInterval(timer);
  }, [page, platformAds.length]);

  useEffect(() => {
    if (page !== 'home' || partnerAds.length < 2) return undefined;
    const timer = setInterval(() => setPartnerAdIndex(index => (index + 1) % partnerAds.length), 20000);
    return () => clearInterval(timer);
  }, [page, partnerAds.length]);

  useEffect(() => {
    if (page !== 'home' || reduceMotion || adTickerContentWidth <= 0 || adTickerViewportWidth <= 0) return undefined;
    adTickerAnim.setValue(0);
    const travelWidth = adTickerViewportWidth + adTickerContentWidth;
    const duration = Math.max(18000, Math.round((travelWidth / 42) * 1000));
    const animation = Animated.loop(Animated.timing(adTickerAnim, {
      toValue: 1, duration, useNativeDriver: true, isInteraction: false,
    }));
    animation.start();
    return () => animation.stop();
  }, [page, reduceMotion, platformAds.length, adTickerContentWidth, adTickerViewportWidth]);

  useEffect(() => {
    if (page !== 'home' || reduceMotion || middleTickerContentWidth <= 0 || middleTickerViewportWidth <= 0) return undefined;
    middleTickerAnim.setValue(0);
    const travelWidth = middleTickerViewportWidth + middleTickerContentWidth;
    const duration = Math.max(18000, Math.round((travelWidth / 42) * 1000));
    const animation = Animated.loop(Animated.timing(middleTickerAnim, { toValue:1, duration, useNativeDriver:true, isInteraction:false }));
    animation.start();
    return () => animation.stop();
  }, [page, reduceMotion, middleTickerContentWidth, middleTickerViewportWidth]);

  useEffect(() => {
    if (page !== 'home' || reduceMotion || bottomTickerContentWidth <= 0 || bottomTickerViewportWidth <= 0) return undefined;
    bottomTickerAnim.setValue(0);
    const travelWidth = bottomTickerViewportWidth + bottomTickerContentWidth;
    const duration = Math.max(18000, Math.round((travelWidth / 42) * 1000));
    const animation = Animated.loop(Animated.timing(bottomTickerAnim, {
      toValue: 1, duration, useNativeDriver: true, isInteraction: false,
    }));
    animation.start();
    return () => animation.stop();
  }, [page, reduceMotion, bottomTickerContentWidth, bottomTickerViewportWidth]);

  useEffect(() => {
    if (!trackingBookingId || page !== 'history') return undefined;
    let active = true;
    const refresh = async () => {
      try {
        const loc = await getTaxiDriverLiveLocation(trackingBookingId);
        if (!active) return;
        setTrackingLocation(loc || null);
        setTrackingLocationError(loc ? '' : (lang === 'hi' ? 'Driver ने अभी Location Share शुरू नहीं की है।' : 'Driver has not shared a location yet.'));
      } catch (error) {
        if (active) setTrackingLocationError(error?.message || String(error));
      }
    };
    refresh();
    const timer = setInterval(refresh, 10000);
    return () => { active = false; clearInterval(timer); };
  }, [trackingBookingId, page, lang]);

  useEffect(() => {
    if (role !== 'admin' || page !== 'bookingsList' || !adminLiveLocationBookingId) return undefined;
    let active = true;
    const refresh = async () => {
      try {
        const loc = await getAdminTaxiDriverLiveLocation(adminLiveLocationBookingId);
        if (active) { setAdminLiveLocation(loc || null); setAdminLiveLocationError(''); }
      } catch (error) {
        if (active) setAdminLiveLocationError(error?.message || String(error));
      }
    };
    refresh();
    const timer = setInterval(refresh, 15000);
    return () => { active = false; clearInterval(timer); };
  }, [role, page, adminLiveLocationBookingId]);

  useEffect(() => {
    supabase.auth.getSession().then(async ({ data }) => {
      const user = data.session?.user || null;
      setSessionUser(user);
      if (user) { try { const access = await getMyAdminAccess(); setAdminAccess(access || null); } catch (_) { setAdminAccess(null); } }
      else setAdminAccess(null);
    });
    const { data: listener } = supabase.auth.onAuthStateChange((_event, session) => {
      const user = session?.user || null;
      setSessionUser(user);
      if (!user) setAdminAccess(null);
      else setTimeout(async () => { try { const access = await getMyAdminAccess(); setAdminAccess(access || null); } catch (_) { setAdminAccess(null); } }, 0);
    });
    return () => listener.subscription.unsubscribe();
  }, []);

  // Share short-lived pre-booking GPS only while an approved driver is Online.
  // Server RPC rejects unapproved/offline drivers; stale presence expires from matching after 2 minutes.
  useEffect(() => {
    if (role !== 'driver' || !driverOnline || !sessionUser?.id) return undefined;
    let active = true;
    let watcher = null;
    let lastUpload = 0;
    (async () => {
      try {
        const permission = await Location.requestForegroundPermissionsAsync();
        if (!permission.granted) throw new Error('Online रहने के लिए Location permission जरूरी है।');
        const first = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
        const c = first.coords;
        await updateMyPrebookingPresence({ latitude: c.latitude, longitude: c.longitude, accuracyMeters: c.accuracy ?? null });
        if (!active) return;
        watcher = await Location.watchPositionAsync({
          accuracy: Location.Accuracy.Balanced, timeInterval: 15000, distanceInterval: 30
        }, async position => {
          if (!active || Date.now() - lastUpload < 12000) return;
          lastUpload = Date.now();
          const coords = position.coords || {};
          try { await updateMyPrebookingPresence({ latitude: coords.latitude, longitude: coords.longitude, accuracyMeters: coords.accuracy ?? null }); }
          catch (error) { console.warn('Pre-booking driver GPS update failed:', error?.message || error); }
        });
      } catch (error) {
        console.warn('Pre-booking driver GPS unavailable:', error?.message || error);
      }
    })();
    return () => {
      active = false;
      if (watcher) watcher.remove();
      clearMyPrebookingPresence().catch(() => {});
    };
  }, [role, driverOnline, sessionUser?.id]);

  // Local Taxi sequential offers expire server-side after 30 seconds; poll frequently
  // so a Driver sees the active offer and can pass it before the next Driver is notified.
  useEffect(() => {
    if (role !== 'driver' || !driverOnline || !sessionUser?.id) return undefined;
    let active = true;
    let inFlight = false;
    const refreshOffers = async () => {
      if (inFlight) return;
      inFlight = true;
      try {
        const rows = await getOpenTaxiBookings();
        if (!active) return;
        if (page === 'rides') setRoleItems(rows || []);
        const localOffer = (rows || []).find(item => item.booking_type === 'local' && item.offer_expires_at);
        if (page !== 'rides' && localOffer && lastNotifiedLocalOfferRef.current !== localOffer.id) {
          lastNotifiedLocalOfferRef.current = localOffer.id;
          Alert.alert('नई Local Taxi Ride', `${localOffer.pickup} → ${localOffer.drop_location}\\n30 सेकंड के भीतर Accept या Pass करें।`, [
            { text:'Rides खोलें', onPress:() => setPage('rides') },
            { text:'Pass / छोड़ें', style:'destructive', onPress:() => runBusy(async() => { await passTaxiBooking(localOffer.id); await refreshOffers(); }) }
          ]);
        }
        if (!localOffer) lastNotifiedLocalOfferRef.current = null;
      } catch (error) {
        if (active) console.warn('Local Taxi sequential offer refresh failed:',error?.message || error);
      } finally { inFlight = false; }
    };
    refreshOffers();
    const timer = setInterval(refreshOffers,3000);
    return () => { active=false; clearInterval(timer); };
  }, [role,page,driverOnline,sessionUser?.id]);

  useEffect(() => {
    const timer = setInterval(() => setDispatchNow(Date.now()),1000);
    return () => clearInterval(timer);
  }, []);

  // Customer History polls only Taxi rows so a newly proposed Driver-specific fare
  // appears without requiring the Customer to leave and reopen the screen.
  useEffect(() => {
    if (role !== 'customer' || page !== 'history' || !sessionUser?.id) return undefined;
    let active = true;
    const refreshTaxiHistory = async () => {
      try {
        const rows = await getMyTaxiBookings();
        if (!active) return;
        const byId = new Map((rows || []).map(item => [item.id,{ ...item,_kind:'Taxi' }]));
        setRemoteItems(old => old.map(item => item._kind === 'Taxi' ? (byId.get(item.id) || item) : item));
      } catch (error) { if (active) console.warn('Taxi fare confirmation refresh failed:',error?.message || error); }
    };
    const timer = setInterval(refreshTaxiHistory,5000);
    refreshTaxiHistory();
    return () => { active=false; clearInterval(timer); };
  }, [role,page,sessionUser?.id]);

  // Keep an approved online driver's open and active taxi rides fresh while the Rides screen is visible.
  // The server RPC remains the authority for approval, service-area, vehicle and expiry checks.
  useEffect(() => {
    if (role !== 'driver' || page !== 'rides' || !driverOnline || !sessionUser?.id) return undefined;
    let active = true;
    let refreshing = false;
    const refreshDriverRideFeed = async () => {
      if (refreshing) return;
      refreshing = true;
      try {
        const results = await Promise.allSettled([
          getOpenTaxiBookings(), getMyActiveTaxiRides(), getMySharingTrips(),
          getMyPendingSharingRequests(), getMySharingHomePickupAdvances(), getMyPendingHomePickupRequests()
        ]);
        if (!active) return;
        if (results[0].status === 'fulfilled') setRoleItems(results[0].value || []);
        else console.warn('Open taxi rides auto-refresh failed:', results[0].reason?.message || results[0].reason);
        if (results[1].status === 'fulfilled') setActiveDriverRides(results[1].value || []);
        else console.warn('Active taxi rides auto-refresh failed:', results[1].reason?.message || results[1].reason);
        if (results[2].status === 'fulfilled') setSharingDriverTrips(results[2].value || []);
        else console.warn('Sharing trips auto-refresh failed:', results[2].reason?.message || results[2].reason);
        if (results[3].status === 'fulfilled') setPendingSharingRequests(results[3].value || []);
        else console.warn('Pending sharing requests auto-refresh failed:', results[3].reason?.message || results[3].reason);
        if (results[4].status === 'fulfilled') setSharingHomePickupAdvances(results[4].value || []);
        else console.warn('Home Pickup advances auto-refresh failed:', results[4].reason?.message || results[4].reason);
        if (results[5].status === 'fulfilled') setPendingHomePickupRequests(results[5].value || []);
        else console.warn('Pending Home Pickup requests auto-refresh failed:', results[5].reason?.message || results[5].reason);
        setDriverRideRefreshAt(new Date());
        const failedFeeds = results.map((item, index) => item.status === 'rejected' ? ['Open Rides', 'Active Rides', 'Sharing Trips', 'Pending Sharing Requests', 'Home Pickup Advances', 'Pending Home Pickup Requests'][index] : null).filter(Boolean);
        setDriverRideRefreshError(failedFeeds.length ? `${failedFeeds.join(', ')} Refresh नहीं हो सके।` : '');
      } catch (error) {
        console.warn('Automatic driver ride refresh failed:', error?.message || error);
      } finally {
        refreshing = false;
      }
    };
    refreshDriverRideFeed();
    const timer = setInterval(refreshDriverRideFeed, 15000);
    return () => {
      active = false;
      clearInterval(timer);
    };
  }, [role, page, driverOnline, sessionUser?.id]);

  useEffect(() => {
    if (role !== 'admin' || page !== 'settings' || adminAccess?.admin_level !== 'owner') return undefined;
    let active = true;
    getAdminSecurityDepositSettings().then(settings => {
      if (!active) return;
      setSecurityDepositSettings(settings);
      if (settings) setForm(old => ({
        ...old,
        security_driver_amount: String(settings.driver_amount ?? 0),
        security_hotel_amount: String(settings.hotel_owner_amount ?? 0)
      }));
    }).catch(error => showError(error));
    return () => { active = false; };
  }, [role, page, adminAccess?.admin_level]);

  useEffect(() => {
    if (role !== 'admin' || page !== 'paymentGateway') return undefined;
    let active = true;
    Promise.all([getAdminPaymentGatewaySettings(), getAdminPaymentTransactions({ limit:100 })]).then(([settings, transactions]) => {
      if (!active) return;
      setPaymentGatewaySettings(settings); setPaymentTransactions(transactions || []);
      if (settings) setForm(old => ({ ...old, gateway_provider: settings.provider || 'none', gateway_environment: settings.environment || 'test', gateway_status: settings.connection_status || 'not_connected', gateway_merchant_id: settings.merchant_id || '', gateway_key_id: settings.key_id || '', gateway_notes: settings.notes || '' }));
    }).catch(error => showError(error));
    return () => { active = false; };
  }, [role, page]);


  // Offer device notifications once per signed-in account; OS permission and manual opt-out are respected.
  // Refresh only for the authenticated account; Demo Mode never starts registration.
  const isDemoPage = page === 'demoMode';
  useEffect(() => {
    const userId = !isDemoPage ? sessionUser?.id : null;
    pushRegistration.setActiveUser(userId);
    if (!userId) return undefined;
    let active = true;
    const refresh = () => pushRegistration.refresh(userId, {offerOnce:role !== 'admin'}).then(status => {
      if (active) setPushState({ userId, status });
    }).catch(() => {});
    refresh();
    const subscription = AppState.addEventListener('change', state => {
      if (state === 'active') refresh();
    });
    return () => {
      active = false;
      subscription.remove();
      pushRegistration.setActiveUser(null);
    };
  }, [sessionUser?.id, isDemoPage, role]);

  // A notification tap opens only the authenticated account's inbox.
  // No account identifier or private message comes from the push payload.
  useEffect(() => {
    const userId = sessionUser?.id;
    if (!userId || isDemoPage || !['android','ios'].includes(Platform.OS)) return undefined;
    let active = true, subscription, lastHandled;
    const open = async (response, n) => {
      if (!active || !isAdminMessageResponse(response)) return;
      const id = response.notification.request.identifier;
      if (typeof id !== 'string' || id === lastHandled) return;
      lastHandled = id;
      try {
        const {data} = await supabase.auth.getSession();
        if (!active || data.session?.user?.id !== userId) return;
        const rows = await getMyNotifications();
        const count = await getMyUnreadNotificationCount();
        const current = await supabase.auth.getSession();
        if (!active || current.data.session?.user?.id !== userId) return;
        setNotificationRows(rows || []); setNotificationUnreadCount(count);
        setForm({}); setPage('notifications');
        await n.clearLastNotificationResponseAsync();
      } catch (_) { lastHandled = undefined; }
    };
    import('expo-notifications').then(async n => {
      if (!active) return;
      installNotificationPresentation(n);
      subscription = n.addNotificationResponseReceivedListener(response => { void open(response,n); });
      const response = await n.getLastNotificationResponseAsync();
      if (active) await open(response,n);
    }).catch(() => {});
    return () => { active=false; subscription?.remove(); };
  }, [sessionUser?.id, isDemoPage]);

  useEffect(() => {
    // Also clear the old account's inbox on a direct account switch.
    setNotificationUnreadCount(0);
    setNotificationRows([]);
    if (!sessionUser?.id) {
      return undefined;
    }
    let active = true;
    const refreshUnread = async () => {
      const { count, error } = await supabase.from('notifications')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', sessionUser.id)
        .is('read_at', null);
      if (!error && active) setNotificationUnreadCount(count || 0);
    };
    refreshUnread();
    const channel = supabase.channel(`user-notifications-${sessionUser.id}`)
      .on('postgres_changes', {
        event: 'INSERT', schema: 'public', table: 'notifications',
        filter: `user_id=eq.${sessionUser.id}`
      }, payload => {
        if (!active || !payload?.new) return;
        setNotificationUnreadCount(old => old + 1);
        setNotificationRows(old => {
          const incoming = payload.new;
          if (!incoming?.id || old.some(item => item.id === incoming.id)) return old;
          return [incoming, ...old].slice(0, 50);
        });
      })
      .subscribe();
    return () => {
      active = false;
      supabase.removeChannel(channel);
    };
  }, [sessionUser?.id]);

  const showError = (error) => {
    if (__DEV__) console.log('Devbhoomi Safar action:',error);
    Alert.alert(lang === 'hi' ? 'समस्या' : 'Error', role === 'admin' ? userErrorMessage(error,lang) : publicBrandMessage(userErrorMessage(error,lang)));
  };

  const runBusy = async (work, successMessage) => {
    if (busy) return;
    setBusy(true);
    try {
      const result = await work();
      if (successMessage) Alert.alert(lang === 'hi' ? 'सफल' : 'Success', successMessage);
      return result;
    } catch (error) {
      showError(error);
    } finally {
      setBusy(false);
    }
  };

  // The ref locks synchronously, before React's next render, even on fast double taps.
  const runHotelBusy = async (work) => {
    if (hotelActionRef.current || busy) return;
    hotelActionRef.current = true;
    try { return await runBusy(work); }
    finally { hotelActionRef.current = false; setHotelPhotoPhase(''); }
  };
  const hotelProgress = () => {
    const labels={preparing:['फोटो तैयार हो रही है…','Preparing photo…'],uploading:['फोटो भेजी जा रही है…','Uploading photo…'],saving:['फोटो की जानकारी सेव हो रही है…','Saving photo details…'],refreshing:['सूची ताज़ा हो रही है…','Refreshing list…']};
    return hotelPhotoPhase ? <View accessibilityLiveRegion="polite" style={{flexDirection:'row',alignItems:'center',gap:10,paddingVertical:12}}><ActivityIndicator color={GREEN}/><Text style={[styles.cardSub,{flex:1}]}>{labels[hotelPhotoPhase]?.[lang==='hi'?0:1]}</Text></View> : null;
  };

  const validateLoginPhone = () => {
    const digits = authPhone.replace(/\D/g, '');
    if (!/^[6-9]\d{9}$/.test(digits)) {
      throw new Error(lang === 'hi' ? 'कृपया 10 अंकों का भारतीय मोबाइल नंबर दर्ज करें।' : 'Enter a valid 10-digit Indian mobile number.');
    }
    return `+91${digits}`;
  };

  const sendLoginOtp = (forceMissedCall = false) => {
    if(loginRequestRef.current || busy)return;
    loginRequestRef.current=true;
    return Promise.resolve(runBusy(async () => {
      const phone = validateLoginPhone();
      const challenge = await startMobilePhoneLogin(phone, lang, forceMissedCall === true);
      setLoginChallenge(challenge);
      setOtpSent(true);
      setAuthCode('');
      setOtpCooldown(60);
    })).finally(()=>{loginRequestRef.current=false;});
  };

  const resendLoginOtp = () => {
    if (otpCooldown > 0) return;
    return sendLoginOtp(loginChallenge?.method === 'missed_call');
  };

  const changeLoginPhone = (value) => {
    setAuthPhone(String(value || '').replace(/\D/g, '').slice(0, 10));
    setOtpSent(false);
    setLoginChallenge(null);
    setAuthCode('');
    setOtpCooldown(0);
  };

  const confirmLoginOtp = () => {
    if(loginRequestRef.current || busy)return;
    loginRequestRef.current=true;
    return Promise.resolve(runBusy(async () => {
    if (loginChallenge?.method==='app_generated'&&!/^\d{6}$/.test(authCode.trim())) throw new Error(lang==='hi'?'छह अंकों का OTP दर्ज करें।':'Enter the six-digit OTP.');
    const verified = await finishMobilePhoneLogin(validateLoginPhone(), loginChallenge, authCode.trim(), lang);
    if(verified?.pending){Alert.alert(lang==='hi'?'मिस्ड कॉल अभी सत्यापित नहीं हुई':'Missed call not verified yet',lang==='hi'?'ऊपर दिए नंबर पर उसी मोबाइल नंबर से मिस्ड कॉल दें, फिर जाँचें।':'Give a missed call from the entered number, then check again.');return;}
    const verifiedUser = verified?.user || null;
    const verifiedSession = verified?.session || null;
    if (!verifiedUser || !verifiedSession?.access_token) {
      throw new Error('OTP सत्यापन के बाद सुरक्षित Login Session नहीं मिला। कृपया OTP दोबारा सत्यापित करें।');
    }
    // Update React state from the verified OTP response itself. Do not wait
    // for the asynchronous auth-state listener before enabling authenticated actions.
    setSessionUser(verifiedUser);
    await upsertMyProfile({ preferred_language: lang });
    setOtpSent(false);
    setLoginChallenge(null);
    setAuthCode('');
    Alert.alert(lang==='hi'?'लॉगिन सफल':'Login successful',lang==='hi'?'आपका मोबाइल नंबर सत्यापित हो गया है।':'Your mobile number is verified.');
    })).finally(()=>{loginRequestRef.current=false;});
  };

  const loadCharDham = () => runBusy(async () => {
    const rows = await getCharDhamRates();
    setCharDhamRates((rows || []).filter(row => row.active));
    setForm({ dham_option:'four_dham', travel_date:'', passenger_count:'1' });
    go('charDham');
  });

  const loadMyCharDhamBookings = () => runBusy(async () => {
    const rows = await getMyCharDhamBookings();
    setMyCharDhamBookings(rows || []);
    go('myCharDhamBookings');
  });

  const loadTours = () => runBusy(async () => {
    const data = await listApprovedTourPackages();
    setTourPackages(data || []);
    go('tour');
  });

  const loadTourismDestinations = () => runBusy(async () => {
    const rows = await getPublishedTourismDestinations();
    setTourismDestinations(rows || []);
    setTourismSearch(''); setTourismMandal('all'); setTourismDistrict('all'); setTourismCategory('all');
    go('tourismExplorer');
  });

  const refreshCustomerHistory = async () => {
    const sources=[['Taxi',getMyTaxiBookings],['Sharing Taxi',getMySharingBookings],['Hotel',getMyHotelBookings],['Tour',getMyTourBookings],['Parcel',getMyParcelBookings]];
    const results=await Promise.allSettled(sources.map(([,load])=>load()));
    if(results.every(x=>x.status==='rejected'))throw results[0].reason;
    const merged=[],failed=[];
    results.forEach((x,i)=>{
      const kind=sources[i][0];
      if(x.status==='rejected'){failed.push(kind);return;}
      for(const row of x.value||[])merged.push({...row,_kind:kind,...(kind==='Sharing Taxi'?{id:row.booking_id}:{}),...(kind==='Hotel'?{hotel_name:row.hotels?.name||row.hotel_name}:{} )});
    });
    setRemoteItems(merged.sort((a,b)=>new Date(b.created_at||0)-new Date(a.created_at||0)));
    try{setMySharingPassengerInsuranceRows(await getMySharingPassengerInsurance()||[]);}catch{}
    if(failed.length)Alert.alert(lang==='hi'?'कुछ बुकिंग लोड नहीं हुईं':'Some bookings could not load',failed.join(', '));
  };
  const loadHistory=()=>runBusy(async()=>{await refreshCustomerHistory();go('history');});

  const requestTaxiCancellation = (booking) => Alert.alert(
    lang === 'hi' ? 'टैक्सी बुकिंग रद्द करें?' : 'Cancel taxi booking?',
    lang === 'hi' ? 'यह विकल्प केवल तब उपलब्ध है जब Driver ने अभी बुकिंग स्वीकार नहीं की है।' : 'You can cancel only while no driver has accepted the booking.',
    [
      { text: lang === 'hi' ? 'नहीं' : 'Keep booking', style: 'cancel' },
      { text: lang === 'hi' ? 'हाँ, रद्द करें' : 'Yes, cancel', style: 'destructive', onPress: () => runBusy(async () => {
        await cancelMyTaxiBooking(booking.id);
        const taxi = await getMyTaxiBookings();
        setRemoteItems(old => old.map(item => {
          if (item._kind !== 'Taxi') return item;
          const fresh = (taxi || []).find(row => row.id === item.id);
          return fresh ? { ...fresh, _kind: 'Taxi' } : item;
        }));
        Alert.alert(lang === 'hi' ? 'बुकिंग रद्द हो गई' : 'Booking cancelled', lang === 'hi' ? 'सर्वर से नई स्थिति प्राप्त कर ली गई है।' : 'The latest booking status has been loaded from the server.');
      }) }
    ]
  );

  const requestSharingCancellation = (booking) => Alert.alert(
    lang === 'hi' ? 'Sharing Taxi बुकिंग रद्द करें?' : 'Cancel Sharing Taxi booking?',
    lang === 'hi' ? 'बुकिंग केवल Departure/Fare Cutoff से पहले रद्द हो सकती है। रद्द करने पर सीटें वापस उपलब्ध होंगी। Home Pickup का ₹100 Advance, 2 घंटे या उससे पहले रद्द करने पर Refund Eligible होगा; 2 घंटे से कम समय पर Advance Non-refundable रहेगा।' : 'Cancellation is allowed only before departure/fare cutoff. Seats will be released. The ₹100 Home Pickup advance is refund-eligible only when cancelled at least 2 hours before departure; otherwise it is non-refundable.',
    [
      { text: lang === 'hi' ? 'नहीं' : 'Keep booking', style: 'cancel' },
      { text: lang === 'hi' ? 'हाँ, रद्द करें' : 'Cancel booking', style: 'destructive', onPress: () => runBusy(async () => {
        await cancelSharingBooking(booking.booking_id || booking.id);
        await refreshCustomerHistory();
        Alert.alert(lang === 'hi' ? 'बुकिंग रद्द हो गई' : 'Booking cancelled', lang === 'hi' ? 'सीटें ट्रिप में वापस जोड़ दी गई हैं।' : 'Seats have been returned to the trip.');
      }) }
    ]
  );

  const requestHotelCancellation = (booking) => {
    const bookingId = booking.id || booking.group_id;
    if (!bookingId) {
      Alert.alert('बुकिंग रद्द नहीं हुई', 'इस रिकॉर्ड में booking group ID नहीं मिली।');
      return;
    }
    Alert.alert(
      lang === 'hi' ? 'होटल बुकिंग रद्द करें?' : 'Cancel hotel booking?',
      lang === 'hi' ? 'रद्द करने का अनुरोध सर्वर पर भेजा जाएगा। Refund की पात्रता और राशि होटल की cancellation policy तथा payment status पर निर्भर करेगी।' : 'A cancellation request will be sent to the server. Refund eligibility and amount depend on the hotel cancellation policy and payment status.',
      [
        { text: lang === 'hi' ? 'नहीं' : 'Keep booking', style: 'cancel' },
        { text: lang === 'hi' ? 'हाँ, रद्द करें' : 'Yes, cancel', style: 'destructive', onPress: () => runBusy(async () => {
          await cancelHotelBooking(bookingId);
          await refreshCustomerHistory();
          Alert.alert(lang === 'hi' ? 'अनुरोध पूरा' : 'Request completed', lang === 'hi' ? 'होटल बुकिंग रद्द करने का अनुरोध सर्वर ने स्वीकार किया। Refund की स्थिति payment provider और cancellation policy के अनुसार जाँचें।' : 'The server accepted the hotel cancellation request. Check refund status according to the payment provider and cancellation policy.');
        }) }
      ]
    );
  };

  const stopTaxiLocationSharing = async (bookingId) => {
    const watcher = locationWatchers.current[bookingId];
    if (watcher) { watcher.remove(); delete locationWatchers.current[bookingId]; }
    const started = await Location.hasStartedLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK).catch(() => false);
    const savedBookingId = await AsyncStorage.getItem(TAXI_BACKGROUND_BOOKING_KEY);
    if (started && (!bookingId || savedBookingId === bookingId)) await Location.stopLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK);
    if (!bookingId || savedBookingId === bookingId) await AsyncStorage.removeItem(TAXI_BACKGROUND_BOOKING_KEY);
    if (bookingId) await stopTaxiLiveLocationSharing(bookingId);
    setSharingLocationBookingIds(old => old.filter(id => id !== bookingId));
  };

  const startTaxiLocationSharing = async (bookingId) => {
    const foreground = await Location.requestForegroundPermissionsAsync();
    if (!foreground.granted) throw new Error('Ride Location Share करने के लिए पहले Location permission दें।');

    const background = await Location.requestBackgroundPermissionsAsync();
    if (!background.granted) throw new Error(lang === 'hi'
      ? 'Background Location अनुमति नहीं मिली। Android Settings में Location access को Allow all the time करें।'
      : 'Background location permission was not granted. In Android Settings, set location access to Allow all the time.');

    const previousBooking = await AsyncStorage.getItem(TAXI_BACKGROUND_BOOKING_KEY);
    const alreadyStarted = await Location.hasStartedLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK);
    if (alreadyStarted && previousBooking && previousBooking !== bookingId) {
      await Location.stopLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK);
    }
    await AsyncStorage.setItem(TAXI_BACKGROUND_BOOKING_KEY, bookingId);

    const initial = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
    const c = initial.coords;
    await updateTaxiLiveLocation({ bookingId, latitude: c.latitude, longitude: c.longitude, accuracyMeters: c.accuracy ?? null, heading: c.heading ?? null, speedMps: c.speed ?? null });

    const isStarted = await Location.hasStartedLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK);
    if (!isStarted) {
      await Location.startLocationUpdatesAsync(TAXI_BACKGROUND_LOCATION_TASK, {
        accuracy: Location.Accuracy.Balanced,
        timeInterval: 10000,
        distanceInterval: 20,
        deferredUpdatesInterval: 10000,
        pausesUpdatesAutomatically: false,
        foregroundService: {
          notificationTitle: lang === 'hi' ? 'देवभूमि सफर — Ride Location चालू' : 'Devbhoomi Safar — Ride location active',
          notificationBody: lang === 'hi' ? 'आपकी Active Ride की Location Customer के साथ Share हो रही है।' : 'Your active ride location is being shared with the customer.',
          killServiceOnDestroy: true
        }
      });
    }
    setSharingLocationBookingIds([bookingId]);
  };

  const t = words[lang];

  const label = (key) => t[key] || key;

  const go = (next, initialForm = {}) => {
    if (hotelActionRef.current) return;
    pickupRequestRevision.current++;
    setForm(initialForm);
    setPage(next);
  };

  const openPartnerDeclaration = async (partnerType, returnPage = 'panel', viewAccepted = false) => {
    const [statuses, doc] = await Promise.all([getMyPartnerDeclarationStatus(), getPartnerDeclarationDocument(partnerType)]);
    const accepted = (statuses || []).some(row => row.partner_type === partnerType && row.accepted_version === doc.version);
    if (!accepted || viewAccepted) { setDeclarationRole(partnerType); setDeclarationDoc(doc); setDeclarationReturnPage(returnPage); setDeclarationAccepted(false); setDeclarationReadOnly(accepted && viewAccepted); setPage('declaration'); return false; }
    return true;
  };

  const openPartnerPanel = async (partnerRole) => {
    // Resolve the persisted Supabase session before calling authenticated
    // partner/declaration RPCs. This avoids exposing AuthSessionMissingError
    // when the home screen is tapped before OTP login has completed/hydrated.
    const { data: authData, error: authError } = await supabase.auth.getSession();
    if (authError) throw authError;
    const activeUser = authData?.session?.user || sessionUser;
    if (!activeUser) {
      Alert.alert(
        lang === 'hi' ? 'मोबाइल OTP लॉगिन जरूरी है' : 'Mobile OTP login required',
        lang === 'hi'
          ? (partnerRole === 'driver'
              ? 'Driver Registration शुरू करने से पहले नीचे अपना मोबाइल नंबर डालकर OTP सत्यापित करें।'
              : 'Hotel Owner Registration शुरू करने से पहले नीचे अपना मोबाइल नंबर डालकर OTP सत्यापित करें।')
          : (partnerRole === 'driver'
              ? 'Please verify your mobile number with OTP below before starting Driver Registration.'
              : 'Please verify your mobile number with OTP below before starting Hotel Owner Registration.')
      );
      return;
    }
    if (!sessionUser) setSessionUser(activeUser);
    setRole(partnerRole);
    const partnerType = partnerRole === 'hotel' ? 'hotel_owner' : partnerRole;
    if (['driver','hotel_owner','vehicle_owner'].includes(partnerType)) {
      const accepted = await openPartnerDeclaration(partnerType, 'panel');
      if (!accepted) return;
    }
    // Load the signed-in partner's existing registration before showing the
    // dashboard. New partners see only the single registration action; existing
    // partners go straight to their own tools without a duplicate Register card.
    if (partnerRole === 'driver') {
      const profile = await getMyDriverProfile();
      setDriverProfile(profile || null);
      if (profile) {
        const [vehicles, documents] = await Promise.all([getMyVehicles(), getMyDriverDocuments()]);
        setOwnedVehicles(vehicles || []);
        setDriverDocumentRows(documents || []);
      } else {
        setOwnedVehicles([]);
        setDriverDocumentRows([]);
      }
    } else if (partnerRole === 'hotel') {
      const hotels = await getMyHotels();
      setOwnedHotels(hotels || []);
    }
    go('panel');
  };


  const update = (key, value) => {
    setForm(old => ({ ...old, [key]: value, ...(page==='rooms'?{_saved:false}:{}) }));
  };

  const chooseParcelProofImage = (bookingId, proofType) => {
    const saveAsset = (asset) => {
      if (!asset?.uri) return;
      if (proofType === 'delivery') setParcelProofPhotos(old => ({ ...old, [bookingId]: asset.uri }));
      else setParcelSignaturePhotos(old => ({ ...old, [bookingId]: asset.uri }));
    };
    const openCamera = async () => {
      const permission = await ImagePicker.requestCameraPermissionsAsync();
      if (!permission.granted) throw new Error('फोटो लेने के लिए Camera permission जरूरी है।');
      const captured = await ImagePicker.launchCameraAsync({ mediaTypes:['images'], allowsEditing:true, quality:0.8 });
      if (!captured.canceled) saveAsset(captured.assets?.[0]);
    };
    const openGallery = async () => {
      const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
      if (!permission.granted) throw new Error('Gallery permission जरूरी है।');
      const picked = await ImagePicker.launchImageLibraryAsync({ mediaTypes:['images'], allowsEditing:true, quality:0.8 });
      if (!picked.canceled) saveAsset(picked.assets?.[0]);
    };
    Alert.alert('Proof चुनें', 'कैमरा से नई फोटो लें या Gallery से चुनें।', [
      { text:'कैमरा', onPress:() => runBusy(openCamera) },
      { text:'Gallery', onPress:() => runBusy(openGallery) },
      { text:'रद्द करें', style:'cancel' }
    ]);
  };

  const validateAdVideoDuration = async (assets) => {
    const videos = (assets || []).filter((asset) => {
      const name = String(asset.name || asset.fileName || asset.uri || '').toLowerCase();
      return /\.(mp4|mov|webm|3gp|m4v)$/i.test(name) || String(asset.mimeType || asset.type || '').startsWith('video/');
    });
    for (const asset of videos) {
      if (Number.isFinite(Number(asset.duration)) && Number(asset.duration) > 0) {
        if (Number(asset.duration) > 20) throw new Error('विज्ञापन वीडियो अधिकतम 20 सेकंड का हो सकता है। कृपया छोटा वीडियो चुनें।');
        continue;
      }
      if (!asset.uri) throw new Error('वीडियो की अवधि जाँची नहीं जा सकी। कृपया दूसरी वीडियो फाइल चुनें।');
      const player = createVideoPlayer(asset.uri);
      try {
        const duration = await new Promise((resolve, reject) => {
          let settled = false;
          let timeout = null;
          let sourceSubscription = null;
          let statusSubscription = null;
          const finish = (callback, value) => {
            if (settled) return;
            settled = true;
            if (timeout) clearTimeout(timeout);
            sourceSubscription?.remove();
            statusSubscription?.remove();
            callback(value);
          };
          timeout = setTimeout(() => finish(reject, new Error('वीडियो की अवधि जाँचने में समय लग गया। कृपया छोटी या दूसरी वीडियो चुनें।')), 15000);
          sourceSubscription = player.addListener('sourceLoad', event => {
            const loadedDuration = Number(event.duration);
            if (Number.isFinite(loadedDuration) && loadedDuration > 0) finish(resolve, loadedDuration);
          });
          statusSubscription = player.addListener('statusChange', event => {
            if (event.status === 'error') finish(reject, new Error('वीडियो फाइल पढ़ी नहीं जा सकी। कृपया दूसरी फाइल चुनें।'));
            else if (event.status === 'readyToPlay' && Number.isFinite(player.duration) && player.duration > 0) finish(resolve, Number(player.duration));
          });
          // The native player may finish loading before listeners are attached.
          if (player.status === 'readyToPlay' && Number.isFinite(player.duration) && player.duration > 0) {
            finish(resolve, Number(player.duration));
          } else if (player.status === 'error') {
            finish(reject, new Error('वीडियो फाइल पढ़ी नहीं जा सकी। कृपया दूसरी फाइल चुनें।'));
          }
        });
        if (!Number.isFinite(duration) || duration <= 0) throw new Error('वीडियो की अवधि जाँची नहीं जा सकी। कृपया दूसरी वीडियो फाइल चुनें।');
        if (duration > 20) throw new Error('विज्ञापन वीडियो अधिकतम 20 सेकंड का हो सकता है। कृपया छोटा वीडियो चुनें।');
      } finally {
        player.release();
      }
    }
  };

  const submit = (overrides = {}) => runBusy(async () => {
    // Resolve the persisted Supabase session at action time instead of relying
    // only on possibly-not-yet-rendered React auth state after OTP verification.
    const { data: authSnapshot, error: authSnapshotError } = await supabase.auth.getSession();
    if (authSnapshotError) throw authSnapshotError;
    const activeSessionUser = authSnapshot?.session?.user || sessionUser || null;
    if (!activeSessionUser) throw new Error('पहले मोबाइल OTP से लॉगिन करें।');
    if (!sessionUser) setSessionUser(activeSessionUser);
    if (page === 'personal' && Array.isArray(form.stops) && form.stops.filter(x => String(x.address || '').trim()).length > 2) throw new Error(lang === 'hi' ? 'Outstation में अधिकतम 2 बीच के Stops जोड़ सकते हैं।' : 'A maximum of 2 intermediate stops is allowed for outstation.');
    let result = null;
    let taxiFareEstimate = null;
    const requiredServiceByPage = {
      local: 'local_taxi',
      personal: 'outstation_taxi',
      sharing: 'sharing_taxi',
      parcel: 'parcel',
      hotelBooking: 'hotel',
      tourBooking: 'tour_packages'
    };
    const requiredServiceKey = requiredServiceByPage[page];
    if (requiredServiceKey && role === 'customer') {
      const liveSettings = await getPlatformServiceSettings();
      if (Array.isArray(liveSettings) && liveSettings.length) setPlatformServices(liveSettings);
      const service = (liveSettings || []).find(row => row.service_key === requiredServiceKey);
      if (!service || service.enabled !== true) {
        throw new Error(service?.customer_message || 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।');
      }
    }
    if (page === 'declaration') {
      if (declarationReadOnly) return;
      if (!declarationAccepted) throw new Error(lang === 'hi' ? 'आगे बढ़ने से पहले घोषणा पढ़कर सहमति दें।' : 'Please read and accept the declaration before continuing.');
      await acceptMyPartnerDeclaration(declarationRole, lang, declarationDoc.version);
      if (declarationRole === 'driver') setRole('driver');
      if (declarationRole === 'hotel_owner') setRole('hotel');
      if (declarationRole === 'vehicle_owner') setRole('vehicle_owner');
      const acceptedRole = declarationRole === 'hotel_owner' ? 'hotel' : declarationRole;
      const returnToPanel = declarationReturnPage === 'panel' && ['driver','hotel','vehicle_owner'].includes(acceptedRole);
      Alert.alert(lang === 'hi' ? 'स्व-घोषणा स्वीकार हुई' : 'Self-declaration accepted', lang === 'hi' ? 'अब संबंधित Registration Form उपलब्ध है।' : 'The relevant registration form is now available.');
      if (returnToPanel) {
        await openPartnerPanel(acceptedRole);
      } else {
        setPage(declarationReturnPage);
      }
      return;
    } else if (page === 'sharing') {
      const trips = await getAvailableSharedTrips();
      setRemoteItems(trips || []);
      go('sharingSearch');
      return;
    } else if (['local','personal'].includes(page)) {
      const liveServiceSettings = await getPlatformServiceSettings();
      if (Array.isArray(liveServiceSettings)) setPlatformServices(liveServiceSettings);
      const requiredServiceKey = page === 'local' ? 'local_taxi' : 'outstation_taxi';
      const requiredService = (liveServiceSettings || []).find(row => row.service_key === requiredServiceKey);
      if (!requiredService || requiredService.enabled !== true) throw new Error(requiredService?.customer_message || 'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।');
      if (!form.pickup || !form.drop) throw new Error('Pickup और Drop भरें।');
      const scheduled = page === 'local'
        ? new Date()
        : parseLocalTravelDateTime(form.date, form.time);
      if (!scheduled || Number.isNaN(scheduled.getTime())) throw new Error('Outstation Personal के लिए यात्रा की तारीख और समय सही भरें।');
      if (page === 'personal' && scheduled.getTime() < Date.now() - 5 * 60 * 1000) throw new Error('Outstation Personal का समय वर्तमान या भविष्य का रखें।');
      if (!form.vehicle) throw new Error('कृपया वाहन चुनें।');
      if (page==='personal' && form.trip_type==='round') {
        const input=personalRoundTripInput(form,scheduled,parseLocalTravelDateTime(form.return_date,form.return_time),lang);
        if (!roundTripQuoteMatches(taxiFarePreview,input)) throw new Error(lang==='hi'?'पहले दोनों तरफ का सर्वर किराया आने दें।':'Wait for the verified both-way fare before booking.');
        result=await bookPersonalRoundTrip(input,taxiFarePreview);
        taxiFareEstimate=result.fareQuote;
      } else {
      let calculatedDistance = Number(form.distance_km || 0);
      if (!calculatedDistance || !['google_maps', 'openrouteservice'].includes(form.route_provider)) {
        const route = await getDrivingRoute(form.pickup, form.drop, { pickup_latitude:form.pickup_latitude, pickup_longitude:form.pickup_longitude, drop_latitude:form.drop_latitude, drop_longitude:form.drop_longitude, pickup_place_id:form.pickup_place_id, drop_place_id:form.drop_place_id }, lang, []);
        calculatedDistance = Number(route.distanceKm);
        setForm(old => ({ ...old, distance_km: String(route.distanceKm), route_duration: route.durationText || '', route_duration_minutes: Number(route.durationMinutes || 0), route_provider: route.provider, route_geometry: route.routeGeometry || [], route_origin_point: route.originPoint || null, route_destination_point: route.destinationPoint || null, route_stop_points: Array.isArray(route.stops) ? route.stops : [], route_updated_at: Date.now() }));
      }
      if (!calculatedDistance || !['google_maps', 'openrouteservice'].includes(form.route_provider)) throw new Error('पहले Route दूरी की गणना करें।');
      try {
        taxiFareEstimate = page === 'local' ? await quoteLocalTaxiFareEstimate({ latitude:Number(form.pickup_latitude), longitude:Number(form.pickup_longitude), pickup:form.pickup, vehicleCategory:form.vehicle, distanceKm:calculatedDistance, scheduledAt:scheduled.toISOString() }) : await quoteNearestDriverTaxiFare({ latitude: Number(form.pickup_latitude), longitude: Number(form.pickup_longitude), dropLatitude: Number(form.drop_latitude), dropLongitude: Number(form.drop_longitude), pickup: form.pickup, vehicleCategory: form.vehicle, distanceKm: calculatedDistance, scheduledAt: scheduled.toISOString(), terrain: 'auto' });
      } catch (fareError) {
        if (__DEV__) console.warn('Taxi fare estimate unavailable:', fareError);
        throw new Error(`अभी इस यात्रा का किराया उपलब्ध नहीं है। कृपया दूसरी गाड़ी या स्थान चुनें, या Devbhoomi Safar सहायता केंद्र से संपर्क करें।`);
      }
      result = await createTaxiBooking({
        booking_type: page === 'local' ? 'local' : 'outstation_personal',
        vehicle_category: form.vehicle,
        pickup: form.pickup, drop_location: form.drop,
        scheduled_at: scheduled.toISOString(),
        distance_km: String(calculatedDistance),
        language: lang,
        pickup_latitude: form.pickup_latitude ? Number(form.pickup_latitude) : null, pickup_longitude: form.pickup_longitude ? Number(form.pickup_longitude) : null,
        drop_latitude: form.drop_latitude ? Number(form.drop_latitude) : null, drop_longitude: form.drop_longitude ? Number(form.drop_longitude) : null,
        pickup_place_id: form.pickup_place_id || null, drop_place_id: form.drop_place_id || null,
        stops: page === 'personal' ? (Array.isArray(form.stops) ? form.stops.filter(x => String(x.address || '').trim()).slice(0, 2) : []) : []
      });
      }
    } else if (page === 'profile') {
      await upsertMyProfile({ full_name: form.name, preferred_language: lang });
      Alert.alert('प्रोफाइल सेव', 'प्रोफाइल backend में सेव हो गई।');
      setForm({});
      return;
    } else if (page === 'parcel') {
      const parcelServiceEnabled = platformServices.some(row => row.service_key === 'parcel' && row.enabled === true);
      if (!parcelServiceEnabled) throw new Error('पार्सल सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।');
      if (!form.pickup || !form.drop) throw new Error('पार्सल pickup और drop भरें।');
      if (!form.shared_trip_id) throw new Error('पार्सल के लिए उपलब्ध Scheduled Outstation Trip चुनें।');
      const parcelTrip = (remoteItems || []).find(trip => trip.id === form.shared_trip_id);
      if (!parcelTrip || new Date(parcelTrip.departure_at).getTime() <= Date.now()) throw new Error('चुनी हुई Scheduled Trip उपलब्ध नहीं है। दोबारा सूची लोड करके चुनें।');
      if (String(parcelTrip.pickup || '').trim().toLowerCase() !== String(form.pickup || '').trim().toLowerCase() || String(parcelTrip.drop_location || '').trim().toLowerCase() !== String(form.drop || '').trim().toLowerCase()) throw new Error('Parcel Pickup और Drop चुनी हुई Scheduled Trip से मेल खाने चाहिए।');
      const parcelTripDate = new Date(parcelTrip.departure_at);
      const parcelTripLocalDate = `${parcelTripDate.getFullYear()}-${String(parcelTripDate.getMonth()+1).padStart(2,'0')}-${String(parcelTripDate.getDate()).padStart(2,'0')}`;
      if (form.date && parcelTripLocalDate !== form.date) throw new Error('Parcel की तारीख चुनी हुई Scheduled Trip की तारीख से मेल नहीं खाती।');
      if (!form.sender_name || !form.sender_mobile || !form.receiver_name || !form.receiver_mobile) throw new Error('Sender और Receiver का नाम और मोबाइल नंबर जरूरी है।');
      if (!/^\d{10}$/.test(String(form.sender_mobile).replace(/\D/g,'')) || !/^\d{10}$/.test(String(form.receiver_mobile).replace(/\D/g,''))) throw new Error('Sender और Receiver के 10 अंकों के मोबाइल नंबर भरें।');
      if (!form.parcel_description || !String(form.parcel_description).trim()) throw new Error('पार्सल का विवरण भरें।');
      if (String(form.parcel_description).trim().length > 1000) throw new Error('पार्सल का विवरण 1000 अक्षरों से कम रखें।');
      if (!form.parcel_weight || !Number.isFinite(Number(form.parcel_weight)) || Number(form.parcel_weight) <= 0 || Number(form.parcel_weight) > 500) throw new Error('पार्सल का वजन 0 से अधिक और 500 KG तक भरें।');
      if (form.parcel_size && String(form.parcel_size).trim().length > 120) throw new Error('पैकिंग का विवरण 120 अक्षरों से कम रखें।');
      if (form.date && !/^\d{4}-\d{2}-\d{2}$/.test(form.date)) throw new Error('Pickup तारीख YYYY-MM-DD में भरें।');
      const bookingId=form.parcel_booking_id||uuidFromHex(makePhotoUploadKey());
      if(!form.parcel_booking_id)setForm(old=>({...old,parcel_booking_id:bookingId}));
      result = await createParcelBooking({
        bookingId, pickup: form.pickup, drop_location: form.drop,
        parcel_details: { description: form.parcel_description, sender_name: form.sender_name, sender_phone: form.sender_mobile, receiver_name: form.receiver_name, receiver_phone: form.receiver_mobile, weight_kg: Number(form.parcel_weight), size: form.parcel_size || '', pickup_date: form.date || null, contact_name: form.sender_name, contact_phone: form.sender_mobile },
        parcel_photo_uri: selectedParcelPhoto?.uri || null, parcel_photo_name: selectedParcelPhoto?.fileName || selectedParcelPhoto?.uri?.split('/').pop() || null,
        pickup_latitude: form.pickup_latitude ? Number(form.pickup_latitude) : null, pickup_longitude: form.pickup_longitude ? Number(form.pickup_longitude) : null,
        drop_latitude: form.drop_latitude ? Number(form.drop_latitude) : null, drop_longitude: form.drop_longitude ? Number(form.drop_longitude) : null,
        pickup_place_id: form.pickup_place_id || null, drop_place_id: form.drop_place_id || null,
        shared_trip_id: form.shared_trip_id
      });
    } else if (page === 'support') {
      const complaintSubject = String(form.name || '').trim() || 'Customer support';
      const complaintMessage = String(form.message || '').trim();
      if (!complaintMessage) throw new Error(lang==='hi'?'कृपया अपनी शिकायत या समस्या लिखें।':'Please describe your complaint or problem.');
      result = await createComplaint({ subject: complaintSubject, description: complaintMessage });
      // Keep the existing Admin complaint record and also open an AI-first private support conversation.
      const supportRole = role === 'hotel' ? 'hotel' : role === 'driver' ? 'driver' : 'customer';
      try {
        const supportThread = await createUnifiedSupportThread({ subject: complaintSubject, body: complaintMessage, userRole: supportRole });
        try { await requestSupportAiAnswer(supportThread.id); }
        catch (aiError) { console.warn('Complaint AI unavailable; Admin complaint remains submitted:', aiError?.message || aiError); }
      } catch (supportError) {
        console.warn('AI support thread could not be opened; Admin complaint remains submitted:', supportError?.message || supportError);
      }
      Alert.alert(lang === 'hi' ? 'शिकायत जमा हो गई' : 'Complaint submitted', lang === 'hi' ? 'आपकी शिकायत Devbhoomi Safar के पास दर्ज हो गई है। जरूरत होने पर सहायता टीम जवाब देगी।' : 'Your complaint has been sent to Devbhoomi Safar. Our support team will reply if needed.');
    } else if (page === 'tourEnquiry') {
      if (!form.package_id || !String(form.package_title || '').trim()) throw new Error('पहले Tour Package चुनें।');
      if (!String(form.name || '').trim()) throw new Error('अपना नाम भरें।');
      if (!/^\d{10}$/.test(String(form.mobile || '').replace(/\D/g,''))) throw new Error('10 अंकों का मोबाइल नंबर भरें।');
      if (form.date && !/^\d{4}-\d{2}-\d{2}$/.test(form.date)) throw new Error('यात्रा तारीख YYYY-MM-DD में भरें।');
      const adults = Math.max(1, Number(form.adults || 1));
      const children = Math.max(0, Number(form.children || 0));
      if (!Number.isInteger(adults) || !Number.isInteger(children) || adults > 50 || children > 50) throw new Error('यात्रियों की संख्या 1 से 50 के बीच रखें।');
      result = await createComplaint({
        subject: `Tour Package Enquiry: ${String(form.package_title).trim()}`,
        description: `Tour Package Enquiry\nPackage: ${String(form.package_title).trim()}\nCustomer: ${String(form.name).trim()}\nMobile: ${String(form.mobile).replace(/\D/g,'')}\nTravel date: ${form.date || 'Not decided'}\nAdults: ${adults}\nChildren: ${children}\nMessage: ${String(form.message || '').trim() || 'No additional message'}`
      });
      Alert.alert(lang === 'hi' ? 'Enquiry भेज दी गई' : 'Enquiry submitted', lang === 'hi' ? 'आपकी यात्रा की जानकारी Devbhoomi Safar सहायता टीम को भेज दी गई है।' : 'Your tour enquiry has been sent to the Devbhoomi Safar support team.');
      setForm({}); go('tour'); return result;
    } else if (page === 'tourBooking') {
      if (!form.package_id) throw new Error('पहले टूर पैकेज चुनें।');
      if (!/^\d{4}-\d{2}-\d{2}$/.test(form.date || '')) throw new Error('यात्रा तारीख YYYY-MM-DD में भरें।');
      result = await createTourBooking({
        packageId: form.package_id, travelDate: form.date,
        adults: Number(form.adults || 1), children: Number(form.children || 0),
        paymentMethod: 'pay_at_hotel'
      });
    } else if (page === 'hotelBooking') {
      if (!form.hotel_id || (!form.room_id && !hotelRoomCart.length) || !form.check_in || !form.check_out) throw new Error('होटल, कमरा और check-in/check-out तारीख जरूरी हैं।');
      if (!isValidHotelCalendarDate(form.check_in) || !isValidHotelCalendarDate(form.check_out)) throw new Error('Check-in और Check-out की सही तारीख YYYY-MM-DD में भरें।');
      const checkInDate = new Date(`${form.check_in}T00:00:00`);
      const checkOutDate = new Date(`${form.check_out}T00:00:00`);
      const today = new Date(); today.setHours(0, 0, 0, 0);
      if (checkInDate < today) throw new Error('पुरानी तारीख में होटल बुकिंग नहीं हो सकती।');
      if (checkOutDate <= checkInDate) throw new Error('Check-out तारीख, check-in के बाद होनी चाहिए।');
      const quantity = Number(form.quantity || 1);
      const guests = Number(form.guests || 1);
      if (!Number.isInteger(quantity) || quantity < 1 || quantity > 10) throw new Error('कमरों की संख्या 1 से 10 के बीच रखें।');
      if (!Number.isInteger(guests) || guests < 1 || guests > 30) throw new Error('मेहमानों की संख्या 1 से 30 के बीच रखें।');
      const selectedItems = hotelRoomCart.length ? hotelRoomCart : [{ room_id: form.room_id, room_type: form.room_type, quantity, guests }];
      if (selectedItems.some(item => !Number.isInteger(Number(item.quantity)) || Number(item.quantity) < 1 || Number(item.quantity) > 10)) throw new Error('हर Room Type की संख्या 1 से 10 के बीच रखें।');
      if (selectedItems.reduce((sum, item) => sum + Number(item.quantity || 0), 0) > 10) throw new Error('एक Booking में कुल 10 से अधिक कमरे नहीं चुन सकते।');
      if (selectedItems.some(item => !item.room_id)) throw new Error('हर चुने हुए कमरे की जानकारी अधूरी है।');
      if (new Set(selectedItems.map(item => item.room_id)).size !== selectedItems.length) throw new Error('एक ही Room Type को Cart में दो बार न जोड़ें।');
      const bookingHotel = (remoteItems || []).find(h => h.id === form.hotel_id);
      const items = allocateRoomGuests(selectedItems, (bookingHotel?.hotel_rooms || []).filter(r=>r.active), guests);
      result = await createHotelBooking({
        hotelId: form.hotel_id, checkIn: form.check_in, checkOut: form.check_out,
        guests: Number(form.guests || 1), paymentMethod: form.payment_method || 'pay_at_hotel', items
      });
      setHotelRoomCart([]);
    } else if (page === 'addVehicle' && role === 'driver') {
      const category = String(form.vehicle || '').trim().toLowerCase();
      const registrationNumber = String(form.registration_number || '').toUpperCase().replace(/\s+/g, '');
      const seats = Number(form.seats);
      if (!['scooter','bike','auto','max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'].includes(category)) throw new Error('पहले सही Vehicle Category चुनें।');
      if (!String(form.vehicle_company || '').trim() || !String(form.vehicle_model || '').trim()) throw new Error('Vehicle Company और Model भरें।');
      if (!['petrol','diesel','electric'].includes(form.fuel_type)) throw new Error('Fuel Type चुनें।');
      if (!/^[A-Z0-9]{6,12}$/.test(registrationNumber)) throw new Error('Vehicle Registration Number सही भरें, जैसे UK07AB1234।');
      if (!Number.isInteger(seats) || seats < 1 || seats > 20) throw new Error('Seats की संख्या 1 से 20 के बीच पूरी संख्या होनी चाहिए।');
      result = await addMyVehicle({ category, company: form.vehicle_company, model: form.vehicle_model, registration_number: registrationNumber, seats, fuel_type: form.fuel_type, facilities: String(form.facilities || '').split(',').map(x=>x.trim()).filter(Boolean), ownerIsSelf: true });
      setOwnedVehicles(old => [result, ...old.filter(vehicle => vehicle.id!==result.id)]);
      setSelectedDriverDocument(null); setSelectedVehicleDocumentId(''); setDriverDocumentExpiry(''); setDocumentType('identity');
      go('documents');
      Alert.alert('वाहन जोड़ा गया', 'वाहन Pending में सेव हुआ है। अब Aadhaar, Driving Licence, RC, Pollution, Insurance, Fitness Certificate और Live Photo अपलोड करें। उसके बाद Service Area चुनें।');
      return result;
    } else if (page === 'publishPersonalRoute' && role === 'driver') {
      if (driverProfile?.verification_status !== 'approved' || !driverProfile?.online) throw new Error('Personal Outstation route डालने के लिए Approved और Online Driver जरूरी है।');
      const selectedVehicle = ownedVehicles.find(vehicle => vehicle.id === form.vehicle_id);
      if (!selectedVehicle || !selectedVehicle.active || selectedVehicle.verification_status !== 'approved' || selectedVehicle.rc_capacity_verified !== true) throw new Error('केवल Approved/Active और RC-verified वाहन चुनें।');
      if (!form.pickup_place_id || !form.drop_place_id || !form.pickup_latitude || !form.drop_latitude) throw new Error('Pickup और Drop को Google Places suggestion से verify करें।');
      const departure = parseLocalTravelDateTime(form.date, form.time);
      if (!departure || departure.getTime() < Date.now() + 15 * 60 * 1000) throw new Error('Departure कम-से-कम 15 मिनट भविष्य का रखें।');
      result = await publishMyPersonalOutstationRoute({ vehicleId:form.vehicle_id, pickup:form.pickup, drop:form.drop, pickupPlaceId:form.pickup_place_id, dropPlaceId:form.drop_place_id, pickupLatitude:form.pickup_latitude, pickupLongitude:form.pickup_longitude, dropLatitude:form.drop_latitude, dropLongitude:form.drop_longitude, departureAt:departure.toISOString(), language:lang });
      setRoleItems(await getMyPersonalOutstationRoutes() || []);
      Alert.alert('Personal Outstation Route सेव', 'आपका route और departure time Customer matching के लिए सेव कर दिया गया है।');
    } else if (page === 'publishTrip' && role === 'driver') {
      if (driverProfile?.verification_status !== 'approved' || !driverProfile?.online) {
        throw new Error('Sharing Trip प्रकाशित करने के लिए Approved Driver और Online स्थिति जरूरी है।');
      }
      const selectedVehicle = ownedVehicles.find(vehicle => vehicle.id === form.vehicle_id);
      if (!selectedVehicle || !selectedVehicle.active || selectedVehicle.verification_status !== 'approved') {
        throw new Error('केवल Devbhoomi Safar से स्वीकृत और सक्रिय वाहन से Sharing Trip प्रकाशित कर सकते हैं।');
      }
      if (!['max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'].includes(String(selectedVehicle.category || '').toLowerCase())) {
        throw new Error('Sharing Trip के लिए केवल Approved Car या Taxi Vehicle मान्य है। Scooter, Bike और Auto केवल Local सेवा के लिए हैं।');
      }
      const departure = parseLocalTravelDateTime(form.date, form.time);
      if (!form.vehicle_id || !form.pickup || !form.drop || !departure) throw new Error('वाहन, Pickup, Drop और जाने की सही तारीख तथा समय चुनें।');
      // Sharing Trip pickup AND drop must both be resolved by Google Places.
      // Drivers may type any village/locality/address manually, but must select
      // the matching Google suggestion so the saved trip has verified place IDs
      // and coordinates instead of unverified free text.
      if (!form.pickup_place_id || !form.pickup_latitude || !form.pickup_longitude) {
        throw new Error(lang === 'hi' ? 'Pickup का पता खुद लिखें या Google सुझाव से सही जगह चुनकर सत्यापित करें।' : 'Enter the pickup address or select the correct Google suggestion to verify it.');
      }
      if (!form.drop_place_id || !form.drop_latitude || !form.drop_longitude) {
        throw new Error(lang === 'hi' ? 'Drop का पता खुद लिखें या Google सुझाव से सही जगह चुनकर सत्यापित करें।' : 'Enter the drop address or select the correct Google suggestion to verify it.');
      }
      const approvedPassengerCapacity = Number(selectedVehicle.rc_passenger_capacity);
      if (selectedVehicle.rc_capacity_verified !== true || !Number.isInteger(approvedPassengerCapacity) || approvedPassengerCapacity < 1) throw new Error('इस Approved Vehicle की RC Passenger Capacity Devbhoomi Safar ने अभी सत्यापित नहीं की है। पहले RC verification पूरा करवाएँ।');
      if (Number(selectedVehicle.seats) > approvedPassengerCapacity) throw new Error('Vehicle में दर्ज seats, verified RC passenger capacity से अधिक हैं। Devbhoomi Safar से वाहन की जानकारी ठीक करवाएँ।');
      // Backend derives trip seats from the immutable Admin-approved physical layout and independently enforces verified RC capacity.
      if (departure.getTime() < Date.now() + 2 * 60 * 60 * 1000) throw new Error('Sharing trip कम से कम 2 घंटे बाद का रखें।');
      const tripInput={vehicleId:form.vehicle_id,pickup:form.pickup,dropLocation:form.drop,
        departureAt:departure.toISOString(),totalSeats:approvedPassengerCapacity,
        pickup_latitude:Number(form.pickup_latitude),pickup_longitude:Number(form.pickup_longitude),pickup_place_id:form.pickup_place_id,
        drop_latitude:Number(form.drop_latitude),drop_longitude:Number(form.drop_longitude),drop_place_id:form.drop_place_id,language:lang};
      if (form.trip_type==='round') {
        const returning=parseLocalTravelDateTime(form.return_date,form.return_time);
        if (!returning || returning<=departure) throw new Error(lang==='hi'?'जाने के बाद का वापसी समय चुनें।':'Choose a return departure after the outbound departure.');
        result=await createSharedTaxiRoundTrip(tripInput,{departureAt:returning.toISOString()});
      } else {
        result=await createSharedTaxiTrip(tripInput);
      }
      Alert.alert('ट्रिप प्रकाशित', form.trip_type==='round'?'जाने और लौटने की दोनों यात्राएँ प्रकाशित हुईं। दोनों की सीटें अलग बुक होंगी।':'Sharing trip request backend में भेज दी गई।');
    } else if (page === 'register' && role === 'vehicle_owner') {
      if (!String(form.name || '').trim()) throw new Error('वाहन मालिक का नाम जरूरी है।');
      result = await registerMyVehicleOwner(form.name);
      Alert.alert(lang === 'hi' ? 'वाहन मालिक पंजीकरण जमा' : 'Vehicle owner registration submitted', lang === 'hi' ? 'आपका आवेदन Devbhoomi Safar को जाँच के लिए भेज दिया गया है।' : 'Your application has been sent to Devbhoomi Safar for verification.');
    } else if (page === 'hotelLocation' && role === 'hotel') {
      if (!form.hotel_id || !form.address) throw new Error('होटल और पूरा पता चुनें।');
      result = await updateMyHotelLocation({ hotelId: form.hotel_id, address: form.address, latitude: form.address_latitude ? Number(form.address_latitude) : null, longitude: form.address_longitude ? Number(form.address_longitude) : null, placeId: form.address_place_id || null });
      const rows = await getMyHotels(); setOwnedHotels(rows || []);
      Alert.alert('होटल का पता अपडेट', 'होटल का पता और चुनी हुई map location सेव हो गई।');
    } else if (page === 'availability' && role === 'hotel') {
      if (!form.room_id || !/^\d{4}-\d{2}-\d{2}$/.test(form.date || '') || form.available_count === undefined || form.available_count === '') throw new Error('कमरा, सही तारीख (YYYY-MM-DD) और उपलब्ध कमरों की संख्या जरूरी है।');
      const room = (ownedHotels || []).flatMap(h => h.hotel_rooms || []).find(r => r.id === form.room_id);
      const count = Number(form.available_count);
      if (!Number.isInteger(count) || count < 0 || (room && count > Number(room.total_inventory))) throw new Error(`उपलब्ध कमरों की संख्या 0 से ${room?.total_inventory ?? 'कुल inventory'} के बीच रखें।`);
      if (form.price_override && (!Number.isFinite(Number(form.price_override)) || Number(form.price_override) < 0)) throw new Error('विशेष किराया शून्य या उससे अधिक होना चाहिए।');
      result = await updateMyRoomInventory({ roomId: form.room_id, stayDate: form.date, availableCount: count, priceOverride: form.price_override || null });
      Alert.alert('Availability अपडेट', 'उस तारीख की room inventory update हो गई।');
      const rows = await getMyRoomInventory(form.room_id, form.date, 30);
      setRoomInventoryRows(rows || []);
    } else if (page === 'tourPackageForm' && role === 'admin') {
      if (!form.title || form.adult_price === undefined || form.adult_price === '' || form.child_price === undefined || !form.duration_days) throw new Error('पैकेज नाम, वयस्क/बच्चा किराया और दिन भरें।');
      result = await saveAdminTourPackage(form);
      const savedPackageId = result?.id || result?.package_id || result;
      if (selectedTourPackagePhoto?.uri) {
        const imagePath = await uploadAdminTourPackageImage({ uri:selectedTourPackagePhoto.uri, fileName:selectedTourPackagePhoto.fileName || selectedTourPackagePhoto.uri.split('/').pop() });
        if (!savedPackageId || typeof savedPackageId !== 'string') throw new Error('पैकेज सेव हुआ, लेकिन फोटो जोड़ने के लिए Package ID नहीं मिली। Edit करके फोटो दोबारा जोड़ें।');
        await setAdminTourPackageImage(savedPackageId, imagePath);
      }
      setSelectedTourPackagePhoto(null); setForm({}); setRoleItems(await getAdminTourPackages() || []); go('tourPackagesList');
      Alert.alert('पैकेज सेव', 'पैकेज Pending approval में सेव हुआ है। मंजूरी के बाद ग्राहक देख पाएँगे।'); return result;
    } else if (page === 'tourismDestinationForm' && role === 'admin') {
      result = await saveAdminTourismDestination(form);
      setForm({}); setRoleItems(await getAdminTourismDestinations() || []); go('tourismDestinationsList');
      Alert.alert('पर्यटन स्थल सेव', 'पर्यटन स्थल सेव हो गया। Publish स्थिति के अनुसार ग्राहक इसे देख पाएँगे।'); return result;
    } else if (page === 'fares' && role === 'admin') {
      if (!['hilly','plain'].includes(form.area_type)) throw new Error('क्षेत्र प्रकार Hilly या Plain चुनें।');
      if (!String(form.vehicle_category || '').trim()) throw new Error('Vehicle Category जरूरी है।');
      for (const key of ['base_fare','minimum_fare','per_km','waiting_rate','night_rate']) {
        const value = Number(form[key]);
        if (form[key] === undefined || form[key] === '' || !Number.isFinite(value) || value < 0) {
          throw new Error(`${label(key)} शून्य या उससे अधिक सही संख्या होनी चाहिए।`);
        }
      }
      for (const key of ['included_km','included_fare']) {
        const value = Number(form[key] || 0);
        if (!Number.isFinite(value) || value < 0) throw new Error(`${label(key)} शून्य या उससे अधिक सही संख्या होनी चाहिए।`);
      }
      if (form.vehicle_category === 'auto' && (Number(form.included_km) <= 0 || Number(form.included_fare) <= 0)) throw new Error('Auto Fare Rule के लिए Included KM और Included Fare दोनों शून्य से अधिक भरें।');
      const discountPercent = Number(form.discount_percent ?? 0);
      if (!Number.isFinite(discountPercent) || discountPercent < 0 || discountPercent > 100) throw new Error('Discount Percentage 0 से 100 के बीच रखें।');
      const activeFrom = form.active_from ? new Date(form.active_from) : new Date();
      if (Number.isNaN(activeFrom.getTime())) throw new Error('लागू होने की तारीख सही format में भरें।');
      result = await createAdminFareRule({ ...form, active_from:activeFrom.toISOString(), active:form.active !== false });
      Alert.alert('Fare rule सेव', form.id ? 'पुराना Fare Rule अपडेट हो गया।' : 'नया Fare Rule सुरक्षित कर दिया गया।');
      const fareRows = await getAdminFareRules(); setRoleItems(fareRows || []); go('faresList');
      setForm({}); return result;
    } else if (page === 'settings' && role === 'admin') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('Account Settings बदलने का अधिकार केवल Admin Owner को है।');
      const fullName = String(form.name || '').trim();
      if (!fullName) throw new Error('Admin का नाम भरें।');
      result = await upsertMyProfile({ full_name: fullName, preferred_language: lang });
      Alert.alert('Account Settings सेव', 'Admin का नाम और भाषा Preference सुरक्षित हो गया।');
      setForm({});
      return result;
    } else if (page === 'paymentGateway' && role === 'admin') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('Payment Gateway Settings बदलने का अधिकार केवल Admin Owner को है।');
      const provider = form.gateway_provider || 'none';
      const environment = form.gateway_environment || 'test';
      const connectionStatus = form.gateway_status || 'not_connected';
      await saveAdminPaymentGatewaySettings({
        provider, environment, connection_status: connectionStatus,
        merchant_id: String(form.gateway_merchant_id || '').trim(), key_id: String(form.gateway_key_id || '').trim(),
        collect_security_deposits: false,
        driver_deposit_enabled: false, hotel_owner_deposit_enabled: false, vehicle_owner_deposit_enabled: false, notes: String(form.gateway_notes || '').trim()
      });
      const latest = await getAdminPaymentGatewaySettings(); setPaymentGatewaySettings(latest);
      Alert.alert('Settings सुरक्षित', 'Gateway अभी Active नहीं है। Secret Key और Webhook बाद में सुरक्षित Server-side configuration से जोड़ेंगे।');
      return;
    } else if (page === 'financialManagement' && role === 'admin') {
      const userId = String(form.finance_partner_user_id || '').trim();
      const amount = Number(form.finance_penalty_amount);
      const reason = String(form.finance_penalty_reason || '').trim();
      if (!userId || !Number.isFinite(amount) || amount <= 0 || reason.length < 8) throw new Error('Partner User ID, सही Penalty राशि और कम-से-कम 8 अक्षरों का कारण भरें।');
      const applied = await applyAdminPartnerPenalty({ userId, partnerType: form.finance_partner_type || 'driver', amount, reason });
      const [summary, ledger] = await Promise.all([getAdminPartnerFinancialSummary(), getAdminPartnerFinancialLedger({ limit:200 })]);
      setAdminFinancialSummary(summary || []); setAdminFinancialLedger(ledger || []);
      setForm(old => ({ ...old, finance_partner_user_id:'', finance_penalty_amount:'', finance_penalty_reason:'' }));
      Alert.alert('Penalty दर्ज हुई', `कुल Penalty ₹${applied?.[0]?.penalty_total ?? amount} · अगली Payout / Settlement से वसूली ₹${applied?.[0]?.payout_or_balance_due ?? amount}`);
      return;
    } else if (page === 'ads' && role === 'admin') {
      const adForm = { ...form, ...overrides };
      if (!String(adForm.title || '').trim() || !adForm.advertiser_type) throw new Error('विज्ञापन का टेक्स्ट जरूरी है।');
      const adStartDate = adForm.start_at || new Date().toISOString().slice(0,10);
      const adEndDate = adForm.end_at || (() => { const d=new Date(); d.setFullYear(d.getFullYear()+1); return d.toISOString().slice(0,10); })();
      const adPlacement = ['poster','devbhoomi_ticker','partner_ticker'].includes(adForm.placement) ? adForm.placement : 'poster';
      const parseAdDate = (value, endOfDay = false) => {
        const raw = String(value || '').trim();
        let y, m, d; let match = /^(\d{4})-(\d{1,2})-(\d{1,2})(?:T.*)?$/.exec(raw);
        if (match) [, y, m, d] = match;
        else { match = /^(\d{1,2})[\/.-](\d{1,2})[\/.-](\d{4})$/.exec(raw); if (!match) return null; [, d, m, y] = match; }
        y=Number(y);m=Number(m);d=Number(d); const dt=new Date(y,m-1,d,endOfDay?23:0,endOfDay?59:0, endOfDay?59:0);
        if(dt.getFullYear()!==y || dt.getMonth()!==m-1 || dt.getDate()!==d) return null; return dt;
      };
      const startAt = parseAdDate(adStartDate, false); const endAt = parseAdDate(adEndDate, true);
      if (!startAt || !endAt || endAt <= startAt) throw new Error('शुरू और समाप्ति की सही तारीख चुनें। समाप्ति तारीख शुरू होने के बाद या उसी दिन हो सकती है।');
      let imagePath = adForm.image_path || null;
      const uploadedMedia = [];
      await validateAdVideoDuration(selectedAdMedia);
      for (const asset of selectedAdMedia) {
        const uploaded = await uploadAdminAdMedia({ uri: asset.uri, fileName: asset.name || asset.fileName || asset.uri.split('/').pop(), mimeType: asset.mimeType || asset.type, size: asset.size });
        uploadedMedia.push(uploaded);
        if (!imagePath && uploaded.media_type === 'image') imagePath = uploaded.path;
      }
      if (selectedAdImage?.uri && !selectedAdMedia.some(item => item.uri === selectedAdImage.uri)) {
        const uploaded = await uploadAdminAdMedia({ uri: selectedAdImage.uri, fileName: selectedAdImage.fileName || selectedAdImage.uri.split('/').pop(), mimeType: selectedAdImage.mimeType, size: selectedAdImage.fileSize });
        uploadedMedia.push(uploaded);
        if (!imagePath && uploaded.media_type === 'image') imagePath = uploaded.path;
      }
      if (adPlacement === 'poster' && !uploadedMedia.some(item => item.media_type === 'image' || item.media_type === 'video')) throw new Error('Poster विज्ञापन के लिए कम से कम एक समर्थित फोटो या वीडियो चुनें।');
      const batchTitles = String(adForm.batch_ad_titles || '').split('\n').map(value => value.trim()).filter(Boolean);
      const batchMessages = String(adForm.batch_ad_messages || '').split('\n');
      if (batchTitles.length > 4) throw new Error('एक बार में अधिकतम 4 अलग विज्ञापन बना सकते हैं।');
      const adTitles = batchTitles.length ? batchTitles : [String(adForm.title).trim()];
      const createdAds = [];
      for (let adIndex = 0; adIndex < adTitles.length; adIndex++) {
        const adResult = await createAdminAd({ ...adForm, title: adTitles[adIndex], message: batchTitles.length ? String(batchMessages[adIndex] || '').trim() : adForm.message, image_path: imagePath, placement: adPlacement, start_at: startAt.toISOString(), end_at: endAt.toISOString(), batch_ad_titles: undefined, batch_ad_messages: undefined });
        const adId = adResult?.id || adResult?.ad_id || adResult;
        if (uploadedMedia.length && !adId) throw new Error(`विज्ञापन ${adIndex + 1} बना, लेकिन media जोड़ने के लिए Advertisement ID नहीं मिली।`);
        for (let i = 0; i < uploadedMedia.length; i++) await attachAdminAdMedia(adId, uploadedMedia[i], i);
        createdAds.push(adResult);
      }
      setSelectedAdImage(null); setSelectedAdMedia([]);
      setForm(old => ({ ...old, batch_ad_titles: '', batch_ad_messages: '' }));
      Alert.alert(`${createdAds.length} विज्ञापन भेजे गए`, 'सभी विज्ञापन inactive/pending बनाए गए हैं। मंजूरी के बाद ही दिखेंगे।');
      const ads = await getAdminAds(); setRoleItems(ads || []); go('adsList');
      return createdAds.length === 1 ? createdAds[0] : createdAds;
    } else {
      throw new Error('इस स्क्रीन का live backend connection अभी अगली integration में जोड़ा जाएगा।');
    }
    if (taxiFareEstimate?.round_trip) {
      Alert.alert(lang==='hi'?'आना-जाना बुकिंग अनुरोध':'Round-trip booking requested', `${lang==='hi'?'जाना':'Outbound'} ₹${taxiFareEstimate.round_trip.outbound_fare} + ${lang==='hi'?'वापसी':'Return'} ₹${taxiFareEstimate.round_trip.return_fare} = ₹${taxiFareEstimate.total_fare}\nBooking ID: ${result.bookingId}`);
    } else if (taxiFareEstimate && !taxiFareEstimate.unavailable) {
      Alert.alert('अनुमानित किराया', `लगभग ₹${taxiFareEstimate.total_fare} (${result?.distanceText || `${form.distance_km} km`} · Server पर ${String(result?.provider || form.route_provider || 'road route').includes('openrouteservice') ? 'OpenRouteService' : 'Google Routes'} route दोबारा जाँचा गया)। अंतिम राशि booking record के fare snapshot के अनुसार होगी।\n\nBooking ID: ${result?.bookingId || 'सेव'}\nबुकिंग अनुरोध भेज दिया गया है।`);
    } else {
      Alert.alert('बुकिंग अनुरोध भेजा गया', 'रिकॉर्ड backend में भेज दिया गया है। स्थिति Booking History में देखें।');
    }
    setForm({});
    return result;
  });

  const loadAdminSection = (section) => runBusy(async () => {
    if (section !== 'dashboard' && !adminMenuAllowed(section)) {
      throw new Error('इस Admin कार्य के लिए आपके खाते को अनुमति नहीं है।');
    }
    if (section === 'partnerSubscriptions') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('केवल Owner Admin Subscription Plans बदल सकता है।');
      const [settings, plans, subscriptions] = await Promise.all([getAdminPartnerSubscriptionSettings(), getAdminPartnerSubscriptionPlans(), getAdminPartnerSubscriptions()]);
      setAdminPartnerSubscriptionSettings(settings || { enabled:false });
      setAdminPartnerSubscriptionPlans(plans || []);
      setAdminPartnerSubscriptions(subscriptions || []);
      go('partnerSubscriptions');
      return;
    }
    if (section === 'subscriptionPayments') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('केवल Owner Admin Subscription Payment approve कर सकता है।');
      setAdminSubscriptionPayments(await getAdminDriverSubscriptionPayments() || []);
      go('subscriptionPayments');
      return;
    }
    if (section === 'rules') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('Partner Rules बदलने का अधिकार केवल Owner Admin को है।');
      setRoleItems(await getAdminPartnerRuleDocuments() || []);
      go('partnerRulesList');
      return;
    }
    if (section === 'safety') {
      setRoleItems(await getAdminSosIncidents(100) || []);
      go('safetyList');
      return;
    }
    if (section === 'documentExpiry') {
      setRoleItems(await getAdminDocumentExpiryAlerts(30) || []);
      go('documentExpiryList');
      return;
    }
    if (section === 'sharingBookings') {
      const bookingRows = await getAdminSharingTaxiBookings() || [];
      setRoleItems(bookingRows);
      try { setAdminSharingPassengerRows(await getAdminSharingPassengerInsurance() || []); }
      catch (passengerError) { setAdminSharingPassengerRows([]); console.warn('Sharing passenger manifest is not available:', passengerError?.message || passengerError); }
      go('sharingBookingsList');
      return;
    }
    if (section === 'driverManagement') {
      setRoleItems(await getAdminDriverManagementList() || []);
      go('driverManagementList');
      return;
    }
    if (section === 'vehicleManagement') {
      setRoleItems(await getAdminVehicleManagementList() || []);
      go('vehicleManagementList');
      return;
    }
    if (section === 'hotelManagement') {
      setRoleItems(await getAdminHotelManagementList() || []);
      go('hotelManagementList');
      return;
    }
    if (section === 'aiAds') { setForm({ advertiser_type: 'platform', placement: 'devbhoomi_ticker', title: '', message: '', start_at: '', end_at: '', ai_prompt: '' }); setSelectedAdImage(null); go('ads'); return; }
    let rows = [];
    if (section === 'serviceControls') {
      const settings = await getPlatformServiceSettings();
      setPlatformServices(settings || []);
      go('serviceControls');
      return;
    }
    if (section === 'paymentGateway') { go('paymentGateway'); return; }
    if (section === 'settings') {
      if (adminAccess?.admin_level !== 'owner') throw new Error('Settings बदलने का अधिकार केवल Owner Admin को है।');
      go('settings');
      return;
    }
    if (section === 'otpVerificationReport') {
      const report = await getAdminOtpVerificationReport();
      setAdminOtpReport(report || null);
      go('otpVerificationReport');
      return;
    }
    if (section === 'dashboard') {
      const summary = await getAdminDashboardSummary();
      // SOS remains isolated until the Customer SOS storage/workflow is verified.
      if (adminMenuAllowed('documentExpiry')) {
        try {
          const documentRows = await getAdminDocumentExpiryAlerts(30);
          summary.document_expiry_alerts = (documentRows || []).filter(item =>
            item.expiry_applicable === true && (!item.expires_on || item.within_alert_window === true)
          );
        } catch (_) { summary.document_expiry_alerts = null; }
      }
      setAdminSummary(summary);
      go('adminDashboard');
      return;
    } else if (section === 'approvals') {
      const canDrivers = adminMenuAllowed('driverDocumentReview');
      const canHotels = adminMenuAllowed('hotelDocumentReview');
      const canAssignAreas = adminMenuAllowed('serviceAreas');
      const [drivers, hotels, areas] = await Promise.all([
        canDrivers ? getAdminPendingDrivers() : Promise.resolve([]),
        canHotels ? getAdminPendingHotels() : Promise.resolve([]),
        canAssignAreas ? getAdminServiceAreas() : Promise.resolve([])
      ]);
      setServiceAreaRows(areas || []);
      setDriverAreaSelections(Object.fromEntries((drivers || []).map(x => [x.user_id, x.admin_service_areas?.length ? x.admin_service_areas : []])));
      const driversWithChecklist = canDrivers ? await Promise.all((drivers || []).map(async driver => {
        try { return { ...driver, _approvalChecklist: await getAdminDriverApprovalChecklist(driver.user_id) }; }
        catch (error) { return { ...driver, _approvalChecklistError: error?.message || 'Checklist उपलब्ध नहीं' }; }
      })) : (drivers || []);
      rows = [...driversWithChecklist.map(x => ({ ...x, _kind: 'driver', _id: x.user_id })),
              ...(hotels || []).map(x => ({ ...x, _kind: 'hotel', _id: x.id }))];
    } else if (section === 'driverDocumentReview') {
      rows = await getAdminPendingDriverDocuments();
    } else if (section === 'driverVehicleReview') {
      rows = await getAdminPendingDriverVehicles();
    } else if (section === 'seatLayouts') {
      rows = await getAdminVehiclesForSeatLayout();
    } else if (section === 'vehicleOwnerReview') {
      rows = await getAdminPendingVehicleOwners();
    } else if (section === 'hotelPhotoReview') {
      rows = await getAdminPendingHotelImages();
    } else if (section === 'hotelDocumentReview') {
      rows = await getAdminPendingHotelDocuments();
    } else if (section === 'fares') rows = await getAdminFareRules();
    else if (section === 'routeFares') { rows = await getAdminPublishedDriverRoutes() || []; }
    else if (section === 'bookings') rows = await getAdminBookings();
    else if (section === 'complaints') rows = await getAdminComplaints();
    else if (section === 'users') rows = await getAdminProfiles();
    else if (section === 'ads') rows = await getAdminAds();
    else if (section === 'adminUsers') { rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); }
    else if (section === 'serviceAreas') {
      const [areas, readiness, fareRules] = await Promise.all([
        getAdminServiceAreas(),
        getAdminTaxiSetupReadiness(),
        getAdminFareRules()
      ]);
      rows = areas || [];
      setServiceAreaRows(rows);
      setTaxiSetupReadiness(readiness || null);
      setTaxiSetupFareRules(fareRules || []);
      setActiveFareRuleCount(Number.isFinite(Number(readiness?.fare_rules?.active)) ? Number(readiness.fare_rules.active) : null);
    }
    else if (section === 'tourPackages') {
      rows = await getAdminTourPackages() || [];
      if (adminMenuAllowed('bookings')) {
        const [ratesResult, bookingsResult, eligibleResult] = await Promise.allSettled([getCharDhamRates(), getAdminCharDhamBookings(), getAdminEligibleCharDhamDrivers()]);
        setCharDhamRates(ratesResult.status === 'fulfilled' ? ratesResult.value || [] : []);
        setAdminCharDhamBookings(bookingsResult.status === 'fulfilled' ? bookingsResult.value || [] : []);
        setCharDhamEligibleDrivers(eligibleResult.status === 'fulfilled' ? eligibleResult.value || [] : []);
        const failed = [ratesResult, bookingsResult, eligibleResult].some(result => result.status === 'rejected');
        setCharDhamAdminLoadError(failed ? 'चारधाम की कुछ जानकारी लोड नहीं हो सकी। Refresh करें या Admin RPC/Permission की जाँच करें।' : '');
      } else {
        setCharDhamRates([]);
        setAdminCharDhamBookings([]);
        setCharDhamEligibleDrivers([]);
        setCharDhamAdminLoadError('');
      }
    }
    else if (section === 'tourismDestinations') rows = await getAdminTourismDestinations();
    else if (section === 'parcelBookings') {
      rows = await getAdminParcelBookings() || [];
      try {
        setAdminParcelOtpRows(await getAdminParcelOtpStatus() || []);
        setAdminParcelOtpLoadError('');
      } catch (otpError) {
        setAdminParcelOtpRows([]);
        setAdminParcelOtpLoadError('Parcel सूची लोड हो गई, लेकिन OTP Audit रिपोर्ट उपलब्ध नहीं है। Admin RPC/Permission की जाँच करें।');
        console.warn('Admin Parcel OTP report unavailable:', otpError?.message || otpError);
      }
    }
    else if (section === 'auditLogs') rows = await getOwnerAuditLogs(200);
    else if (section === 'financialManagement') {
      const [summary, ledger] = await Promise.all([getAdminPartnerFinancialSummary(), getAdminPartnerFinancialLedger({ limit:200 })]);
      setAdminFinancialSummary(summary || []); setAdminFinancialLedger(ledger || []);
      rows = summary || [];
    }
    setRoleItems(rows || []);
    const pageBySection = {
      approvals: 'approvalsList', routeFares: 'routeFaresList', driverDocumentReview: 'driverDocumentReviewList', driverVehicleReview: 'driverVehicleReviewList', seatLayouts: 'seatLayoutsList', vehicleOwnerReview: 'vehicleOwnerReviewList', hotelPhotoReview: 'hotelPhotoReviewList',
      hotelDocumentReview: 'hotelDocumentReviewList', fares: 'faresList',
      bookings: 'bookingsList', complaints: 'complaintsList', users: 'usersList', ads: 'adsList', adminUsers: 'adminUsersList', tourPackages: 'tourPackagesList', tourismDestinations: 'tourismDestinationsList', parcelBookings: 'parcelBookingsList', auditLogs: 'auditLogsList', financialManagement: 'financialManagement'
    };
    go(pageBySection[section] || (section + 'List'));
  });

  const loadMyAdminAccess = async () => {
    const access = await getMyAdminAccess();
    setAdminAccess(access || null);
    return access || null;
  };

  const adminMenuAllowed = (key) => {
    // SOS access is permission-gated below; Owner Admin has full access,
    // while Operators require the complaints permission and the RPC rechecks it.
    if (!adminAccess || adminAccess.active === false) return false;
    if (adminAccess.admin_level === 'owner') return true;
    const permissions = Array.isArray(adminAccess.permissions) ? adminAccess.permissions : [];
    const required = {
      approvals: ['driver_verification','hotel_verification'],
      driverDocumentReview: ['driver_verification'],
      driverVehicleReview: ['driver_verification'],
      seatLayouts: ['driver_verification'],
      vehicleOwnerReview: ['driver_verification'],
      hotelPhotoReview: ['hotel_media_review'],
      hotelDocumentReview: ['hotel_verification'],
      supportChat: ['hotel_support'],
      supportInbox: ['hotel_support'],
      fares: ['fare_management'],
      routeFares: ['fare_management'],
      users: ['reports'],
      bookings: ['booking_management'],
      complaints: ['complaints'],
      safety: ['complaints'],
      documentExpiry: ['driver_verification','hotel_verification'],
      sharingBookings: ['booking_management'],
      driverManagement: ['driver_verification'],
      vehicleManagement: ['driver_verification'],
      hotelManagement: ['hotel_verification'],
      ads: ['advertisements'],
      aiAds: ['advertisements'],
      reports: ['reports'],
      otpVerificationReport: ['reports'],
      financialManagement: ['finance'],
      paymentGateway: ['finance'],
      subscriptionPayments: ['finance'],
      serviceAreas: ['service_area_management'],
      serviceControls: ['service_area_management'],
      tourPackages: ['booking_management','tourism_management'],
      tourismDestinations: ['tourism_management'],
      parcelBookings: ['booking_management']
    };
    if (key === 'dashboard') return true;
    if (key === 'subscriptionPayments' || key === 'partnerSubscriptions' || key === 'adminMessages' || key === 'paymentGateway') return adminAccess.admin_level === 'owner';
    if (key === 'adminUsers') return false;
    if (key === 'auditLogs') return adminAccess.admin_level === 'owner';
    if (key === 'settings') return adminAccess.admin_level === 'owner';
    return key === 'approvals'
      ? required[key].some(permission => permissions.includes(permission))
      : (required[key] || []).some(permission => permissions.includes(permission));
  };

  const openUnifiedSupport = () => runBusy(async () => {
    const rows = await getUnifiedSupportThreads();
    setUnifiedSupportThreads(rows || []);
    setUnifiedSupportThreadId(null); setUnifiedSupportMessages([]);
    setUnifiedSupportSubject(''); setUnifiedSupportText('');
    go('supportInbox');
  });
  const openUnifiedSupportThread = (thread) => runBusy(async () => {
    const rows = await getUnifiedSupportMessages(thread.id);
    setUnifiedSupportThreadId(thread.id); setUnifiedSupportMessages(rows || []);
  });
  const openHotelChat = () => runBusy(async () => {
    const rows = await getHotelSupportThreads();
    setChatThreads(rows || []);
    setChatThreadId(null); setChatMessages([]); setChatText(''); setChatAttachment(null);
    go('supportChat');
  });

  const panelTitle = {
    customer: 'customer',
    driver: 'driver',
    hotel: 'hotel',
    vehicle_owner: 'vehicle_owner',
    admin: 'admin'
  };

  const Button = ({ title, onPress, color = premiumActive ? premium.action : GREEN, disabled = false, compact = false, selected = false, testID, accessibilityLabel }) => (
    <TouchableOpacity
      testID={testID}
      accessibilityLabel={accessibilityLabel}
      style={[styles.button, { backgroundColor: color, opacity: disabled || busy ? 0.55 : 1 }, premiumActive && compact && {width:'auto',flexGrow:1,minWidth:80,marginTop:0,marginBottom:0,paddingVertical:10,backgroundColor:selected?premium.pale:premium.white,borderWidth:1,borderColor:selected?premium.sky:premium.border}]}
      onPress={onPress}
      disabled={disabled || busy}
    >
      <Text style={[styles.buttonText,premiumActive && compact && {color:premium.navy,fontSize:13}]}>{busy ? (lang==='hi'?'कृपया प्रतीक्षा करें…':'Please wait…') : title}</Text>
    </TouchableOpacity>
  );

  const clearTaxiRouteSnapshot = {
    distance_km: '', route_duration: '', route_provider: null, route_geometry: [],
    route_origin_point: null, route_destination_point: null, route_stop_points: [], route_updated_at: null
  };
  const locationFields = ['pickup','drop','address'];
  const focusLocationField = field => {
    if (activeLocationField===field) return;
    if(locationSearchTimer.current) clearTimeout(locationSearchTimer.current);
    locationSearchSequence.current++;
    setLocationSuggestions([]);
    setActiveLocationField(field);
  };
  const onLocationTextChange = (field, value) => {
    if(field==='pickup')pickupRequestRevision.current++;
    // Typing after selecting a Place invalidates its old coordinates/Place ID.
    setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, [field]: value,
      [`${field}_latitude`]: '', [`${field}_longitude`]: '', [`${field}_place_id`]: '' }));
    setActiveLocationField(field);
    setLocationSuggestions([]);
    if (locationSearchTimer.current) clearTimeout(locationSearchTimer.current);
    const sequence = ++locationSearchSequence.current;
    if (value.trim().length < 3) return;
    // Debounce requests to reduce Places API calls and avoid stale suggestion results.
    locationSearchTimer.current = setTimeout(async () => {
      try {
        const rows = await searchGooglePlaces(value.trim(), lang === 'en' ? 'en' : 'hi');
        if (sequence === locationSearchSequence.current) setLocationSuggestions(rows);
      } catch (_) {
        if (sequence === locationSearchSequence.current) setLocationSuggestions([]);
      }
    }, 350);
  };
  const chooseGooglePlace = async (field, item) => {
    if(field==='pickup')pickupRequestRevision.current++;
    if(locationSearchTimer.current)clearTimeout(locationSearchTimer.current);
    const revision=++locationSearchSequence.current;
    const details = await getGooglePlaceDetails(item.placeId);
    if(revision!==locationSearchSequence.current)return;
    setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, [field]:details.address || item.description || item.mainText || '', [`${field}_latitude`]:String(details.latitude ?? ''), [`${field}_longitude`]:String(details.longitude ?? ''), [`${field}_place_id`]:details.place_id }));
    setLocationSuggestions([]); setActiveLocationField(null);
  };
  const onStopTextChange = (index, value) => {
    setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, stops: (old.stops || []).map((item, i) => i === index ? { ...item, address: value, place_id: null, latitude: null, longitude: null } : item) }));
    const field = `stop-${index}`;
    setActiveLocationField(field);
    setLocationSuggestions([]);
    if (locationSearchTimer.current) clearTimeout(locationSearchTimer.current);
    const sequence = ++locationSearchSequence.current;
    if (value.trim().length < 3) return;
    locationSearchTimer.current = setTimeout(async () => {
      try {
        const rows = await searchGooglePlaces(value.trim(), lang === 'en' ? 'en' : 'hi');
        if (sequence === locationSearchSequence.current) setLocationSuggestions(rows);
      } catch (_) {
        if (sequence === locationSearchSequence.current) setLocationSuggestions([]);
      }
    }, 350);
  };
  const chooseStopPlace = async (index, item) => {
    if(locationSearchTimer.current)clearTimeout(locationSearchTimer.current);
    const revision=++locationSearchSequence.current;
    const details = await getGooglePlaceDetails(item.placeId);
    if(revision!==locationSearchSequence.current)return;
    setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, stops: (old.stops || []).map((stop, i) => i === index ? { ...stop, address: details.address || item.description || item.mainText || '', place_id: details.place_id || item.placeId, latitude: details.latitude ?? null, longitude: details.longitude ?? null } : stop) }));
    setLocationSuggestions([]); setActiveLocationField(null);
  };
  const hasValidMapCoordinate = point => point && point.latitude !== null && point.latitude !== undefined && point.longitude !== null && point.longitude !== undefined && String(point.latitude).trim() !== '' && String(point.longitude).trim() !== '' && Number.isFinite(Number(point.latitude)) && Number.isFinite(Number(point.longitude)) && Number(point.latitude) >= -90 && Number(point.latitude) <= 90 && Number(point.longitude) >= -180 && Number(point.longitude) <= 180;
  const mapRoutePoints = (Array.isArray(form.route_geometry) ? form.route_geometry : []).filter(hasValidMapCoordinate).map(point => ({ latitude: Number(point.latitude), longitude: Number(point.longitude) }));
  const mapRouteBounds = mapRoutePoints.length ? mapRoutePoints.reduce((bounds, point) => ({
    minLat: Math.min(bounds.minLat, Number(point.latitude)), maxLat: Math.max(bounds.maxLat, Number(point.latitude)),
    minLng: Math.min(bounds.minLng, Number(point.longitude)), maxLng: Math.max(bounds.maxLng, Number(point.longitude))
  }), { minLat: 90, maxLat: -90, minLng: 180, maxLng: -180 }) : null;
  const mapRouteCenter = mapRouteBounds ? {
    latitude: (mapRouteBounds.minLat + mapRouteBounds.maxLat) / 2,
    longitude: (mapRouteBounds.minLng + mapRouteBounds.maxLng) / 2
  } : null;
  const mapRouteSpan = mapRouteBounds ? Math.max(mapRouteBounds.maxLat - mapRouteBounds.minLat, mapRouteBounds.maxLng - mapRouteBounds.minLng, 0.005) : 0;
  const mapRouteMarkers = [
    hasValidMapCoordinate(form.route_origin_point) ? { id: 'pickup', coordinates: { latitude: Number(form.route_origin_point.latitude), longitude: Number(form.route_origin_point.longitude) }, title: lang === 'hi' ? 'Pickup' : 'Pickup', snippet: form.pickup || '' } : null,
    ...(Array.isArray(form.route_stop_points) ? form.route_stop_points.map((stop, index) => hasValidMapCoordinate(stop) ? { id: `stop-${index + 1}`, coordinates: { latitude: Number(stop.latitude), longitude: Number(stop.longitude) }, title: `${lang === 'hi' ? 'Stop' : 'Stop'} ${index + 1}`, snippet: stop.address || '' } : null) : []),
    hasValidMapCoordinate(form.route_destination_point) ? { id: 'drop', coordinates: { latitude: Number(form.route_destination_point.latitude), longitude: Number(form.route_destination_point.longitude) }, title: lang === 'hi' ? 'Drop' : 'Drop', snippet: form.drop || '' } : null
  ].filter(Boolean);
  const renderField = (field, keyboardType = 'default') => {
    // These IDs come from owned/currently selected records, not from a customer or partner typing them.
    if (role !== 'admin' && ['hotel_id','room_id','vehicle_id'].includes(field)) return null;
    // All audited fields have localized, context-specific guidance; never fill a value from the hint.
    const guidance = getFormGuidance(field,lang,page,role) || {
      label:label(field),placeholder:lang==='hi'?`${label(field)} भरें`:`Enter ${label(field)}`
    };
    if (['date','time','start_at','end_at','return_date','return_time'].includes(field)) {
      const isDate = !['time','return_time'].includes(field);
      const dateTimeGuidance = field === 'return_date' ? {label:lang==='hi'?'वापसी की तारीख':'Return date',placeholder:lang==='hi'?'वापसी की तारीख चुनें':'Select return date'} : field === 'return_time' ? {label:lang==='hi'?'वापसी का समय':'Return time',placeholder:lang==='hi'?'वापसी का समय चुनें':'Select return time'} : guidance;
      const rawDate = String(form[field] || '');
      const isoMatch = /^(\d{4}-\d{2}-\d{2})/.exec(rawDate); const isoDate = isoMatch ? isoMatch[1] : '';
      const parsedDate = isoDate ? new Date(`${isoDate}T12:00:00`) : new Date();
      const displayDate = isoDate
        ? `${isoDate.slice(8,10)}/${isoDate.slice(5,7)}/${isoDate.slice(0,4)}`
        : (rawDate || dateTimeGuidance.placeholder);
      const monthStart = new Date(calendarMonth.getFullYear(), calendarMonth.getMonth(), 1);
      const firstWeekday = monthStart.getDay();
      const daysInMonth = new Date(calendarMonth.getFullYear(), calendarMonth.getMonth()+1, 0).getDate();
      const calendarCells = [...Array(firstWeekday).fill(null), ...Array.from({length:daysInMonth},(_,i)=>i+1)];
      const monthLabel = calendarMonth.toLocaleDateString(lang === 'hi' ? 'hi-IN' : 'en-IN', {month:'long',year:'numeric'});
      const timeValue = String(form[field] || '');
      const timeDisplay = /^\d{2}:\d{2}$/.test(timeValue) ? (() => { const [h,m]=timeValue.split(':').map(Number); return `${h%12 || 12}:${String(m).padStart(2,'0')} ${h>=12?'PM':'AM'}`; })() : (timeValue || dateTimeGuidance.placeholder);
      return <View key={field} style={styles.fieldWrap}>
        <Text style={styles.fieldLabel}>{dateTimeGuidance.label}</Text>
        <TouchableOpacity testID={field==='return_date'?'dsafar-return-date':field==='return_time'?'dsafar-return-time':undefined} accessibilityRole="button" accessibilityLabel={dateTimeGuidance.label} activeOpacity={0.8} style={[styles.input,{minHeight:54,justifyContent:'center'}]} onPress={() => {
          if (isDate) {
            const current = String(form[field] || ''); const d = /^\d{4}-\d{2}-\d{2}$/.test(current) ? new Date(`${current}T12:00:00`) : new Date();
            setDateTimePicker(null); openNativeDateTimePicker(field, form[field], true, update);
          } else {
            const m = /^(\d{2}):(\d{2})$/.exec(form[field] || '');
            const h = m ? Number(m[1]) : 10; setPickerHour(h%12 || 12); setPickerMinute(m ? Number(m[2]) : 0); setPickerPeriod(h>=12?'PM':'AM');
            setDateTimePicker(null); openNativeDateTimePicker(field, form[field], false, update);
          }
        }}>
          <Text style={{fontSize:18,color:form[field]?'#17212B':FORM_HINT_COLOR,paddingRight:92}}>{isDate ? displayDate : timeDisplay}</Text>
          <View style={{position:'absolute',right:10,flexDirection:'row',alignItems:'center',backgroundColor:'#E7F4FB',borderRadius:9,paddingHorizontal:10,paddingVertical:7}}>
            <Text style={{fontSize:18}}>{isDate ? '📅' : '🕒'}</Text>
            <Text style={{fontSize:12,fontWeight:'800',color:'#126A9A',marginLeft:5}}>{isDate ? (lang==='hi'?'कैलेंडर':'Calendar') : (lang==='hi'?'समय':'Time')}</Text>
          </View>
        </TouchableOpacity>
        {page === 'parcel' && field === 'date' ? <Text style={{fontSize:13,color:'#52697B',marginTop:5}}>{lang==='hi'?'📅 तारीख चुनने के लिए इस बॉक्स पर टैप करें।':'📅 Tap this box to open the calendar and select a date.'}</Text> : null}
        {dateTimePicker === field ? <View style={{borderWidth:1,borderColor:'#C9DCEC',borderRadius:14,padding:12,marginTop:8,backgroundColor:'#F7FBFE'}}>
          {isDate ? <>
            <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginBottom:10}}>
              <TouchableOpacity onPress={()=>setCalendarMonth(new Date(calendarMonth.getFullYear(),calendarMonth.getMonth()-1,1))} style={{padding:10}}><Text style={{fontSize:22,color:DARK}}>‹</Text></TouchableOpacity>
              <Text style={{fontSize:17,fontWeight:'700',color:DARK}}>{monthLabel}</Text>
              <TouchableOpacity onPress={()=>setCalendarMonth(new Date(calendarMonth.getFullYear(),calendarMonth.getMonth()+1,1))} style={{padding:10}}><Text style={{fontSize:22,color:DARK}}>›</Text></TouchableOpacity>
            </View>
            <View style={{flexDirection:'row',flexWrap:'wrap'}}>
              {(lang==='hi'?['रवि','सोम','मंगल','बुध','गुरु','शुक्र','शनि']:['Sun','Mon','Tue','Wed','Thu','Fri','Sat']).map((d,i)=><View key={`wd-${i}`} style={{width:'14.285%',alignItems:'center',paddingVertical:7}}><Text style={{fontWeight:'700',color:'#52697B'}}>{d}</Text></View>)}
              {calendarCells.map((day,i)=>{
                if(!day) return <View key={`blank-${i}`} style={{width:'14.285%',height:42}}/>;
                const chosen = form[field] === `${calendarMonth.getFullYear()}-${String(calendarMonth.getMonth()+1).padStart(2,'0')}-${String(day).padStart(2,'0')}`;
                return <TouchableOpacity key={`day-${day}`} onPress={()=>{const value=`${calendarMonth.getFullYear()}-${String(calendarMonth.getMonth()+1).padStart(2,'0')}-${String(day).padStart(2,'0')}`;update(field,value);setDateTimePicker(null);}} style={{width:'14.285%',height:42,alignItems:'center',justifyContent:'center',borderRadius:22,backgroundColor:chosen?GREEN:'transparent'}}><Text style={{fontWeight:chosen?'800':'500',color:chosen?'white':'#17212B'}}>{day}</Text></TouchableOpacity>;
              })}
            </View>
            <TouchableOpacity onPress={()=>{const d=new Date();update(field,`${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`);setCalendarMonth(new Date(d.getFullYear(),d.getMonth(),1));setDateTimePicker(null);}} style={{alignSelf:'flex-end',padding:10}}><Text style={{color:GREEN,fontWeight:'700'}}>{lang==='hi'?'आज':'Today'}</Text></TouchableOpacity>
          </> : <>
            <Text style={{textAlign:'center',fontSize:17,fontWeight:'700',color:DARK,marginBottom:12}}>{lang==='hi'?'समय चुनें':'Select time'}</Text>
            <View style={{flexDirection:'row',alignItems:'center',justifyContent:'center',gap:14}}>
              <View style={{alignItems:'center'}}><TouchableOpacity onPress={()=>setPickerHour(h=>h===12?1:h+1)} style={{padding:8}}><Text style={{fontSize:24,color:GREEN}}>＋</Text></TouchableOpacity><Text style={{fontSize:30,fontWeight:'700',color:DARK}}>{String(pickerHour).padStart(2,'0')}</Text><TouchableOpacity onPress={()=>setPickerHour(h=>h===1?12:h-1)} style={{padding:8}}><Text style={{fontSize:24,color:GREEN}}>－</Text></TouchableOpacity></View>
              <Text style={{fontSize:30,fontWeight:'700',color:DARK}}>:</Text>
              <View style={{alignItems:'center'}}><TouchableOpacity onPress={()=>setPickerMinute(m=>(m+5)%60)} style={{padding:8}}><Text style={{fontSize:24,color:GREEN}}>＋</Text></TouchableOpacity><Text style={{fontSize:30,fontWeight:'700',color:DARK}}>{String(pickerMinute).padStart(2,'0')}</Text><TouchableOpacity onPress={()=>setPickerMinute(m=>(m+55)%60)} style={{padding:8}}><Text style={{fontSize:24,color:GREEN}}>－</Text></TouchableOpacity></View>
              <View style={{gap:8}}>{['AM','PM'].map(period=><TouchableOpacity key={period} onPress={()=>setPickerPeriod(period)} style={{paddingVertical:9,paddingHorizontal:14,borderRadius:8,backgroundColor:pickerPeriod===period?GREEN:'#E4EDF4'}}><Text style={{fontWeight:'700',color:pickerPeriod===period?'white':DARK}}>{period}</Text></TouchableOpacity>)}</View>
            </View>
            <TouchableOpacity onPress={()=>{const h=(pickerHour%12)+(pickerPeriod==='PM'?12:0);update(field,`${String(h).padStart(2,'0')}:${String(pickerMinute).padStart(2,'0')}`);setDateTimePicker(null);}} style={{backgroundColor:GREEN,padding:13,borderRadius:10,marginTop:12,alignItems:'center'}}><Text style={{color:'white',fontWeight:'800',fontSize:16}}>{lang==='hi'?'समय सेट करें':'Set time'}</Text></TouchableOpacity>
          </>}
        </View> : null}
      </View>;
    }
    return (
      <View key={field} style={styles.fieldWrap}>
        <Text style={styles.fieldLabel}>{guidance.label}</Text>
        <TextInput testID={`dsafar-input-${field}`} style={[styles.input,guidance.multiline?{minHeight:100,textAlignVertical:'top'}:null]} multiline={!!guidance.multiline} accessibilityLabel={guidance.label} placeholder={guidance.placeholder} placeholderTextColor={FORM_HINT_COLOR} value={String(form[field] ?? '')} keyboardType={role==='driver' && field==='seats'?'number-pad':guidance.keyboardType || keyboardType}
          autoCapitalize={role==='driver' && field==='registration_number'?'characters':undefined}
          autoCorrect={role==='driver' && field==='registration_number'?false:undefined}
          maxLength={role==='driver' && field==='seats'?2:undefined}
          onChangeText={(v) => locationFields.includes(field) ? onLocationTextChange(field,v) : update(field,v)}
          onFocus={() => {
            if (locationFields.includes(field)) focusLocationField(field);
          }} />
        {!!guidance.helper && <Text style={styles.fieldHint}>{guidance.helper}</Text>}
        {locationFields.includes(field) && activeLocationField === field && locationSuggestions.length > 0 ? <View style={styles.locationSuggestions}>
          {locationSuggestions.map(item => <TouchableOpacity key={item.placeId} style={styles.locationSuggestion} onPress={() => runBusy(() => chooseGooglePlace(field,item))}>
            <Text style={styles.cardTitle}>{item.mainText}</Text><Text style={styles.cardSub}>{item.secondaryText || item.description}</Text>
          </TouchableOpacity>)}
        </View> : null}
        {locationFields.includes(field) ? <Text style={styles.cardSub}>{lang==='hi'?'जगह न मिले तो पूरा पता लिख सकते हैं।':'If a place is not listed, enter its full address.'}</Text> : null}
      </View>
    );
  };

  const Card = ({ title, subtitle, onPress, icon, imageUri, admin = false, tile = false, iconKey }) => {
    const usePremium = premiumActive && !admin;
    const iconName = premiumIconNames[iconKey] || ({'🚕':'taxi','🚖':'taxi','🚙':'car','🚗':'car','🚐':'van-passenger','🏨':'bed','📦':'package-variant-closed','📋':'clipboard-text-outline','📄':'file-document-outline','📍':'map-marker-outline','👤':'account-circle-outline','🔔':'bell-outline','🗺️':'map-outline','🏔️':'image-filter-hdr','💬':'chat-outline','🛏️':'bed','📅':'calendar','💰':'wallet-outline'})[icon];
    return (
      <TouchableOpacity
        style={[styles.card, admin && { backgroundColor:'#FFFFFF', borderRadius:20, borderColor:'#DCE7EF', borderLeftWidth:5, borderLeftColor:ADMIN_ORANGE, elevation:5, shadowColor:ADMIN_DEEP, shadowOpacity:0.12, shadowRadius:8, shadowOffset:{width:0,height:3} }, usePremium && tile && premiumLayout.panelTile]}
        onPress={onPress}
        activeOpacity={0.82}
      >
        {imageUri ? <Image source={{ uri: imageUri }} style={[styles.cardImage,usePremium && tile && {marginRight:0,marginBottom:8}]} /> : usePremium && iconName ? <View style={[premiumLayout.cardIconBox,tile && premiumLayout.tileIcon]}><MaterialCommunityIcons name={iconName} size={25} color={premium.sky} /></View> : <Text style={[styles.cardIcon, admin && { fontSize:29, color:ADMIN_SKY }]}>{icon || '📌'}</Text>}
        <View style={[{ flex: 1 },usePremium && tile && premiumLayout.tileBody]}>
          <Text style={[styles.cardTitle, admin && { color:ADMIN_DEEP, fontSize:16, fontWeight:'900' },usePremium && tile && premiumLayout.tileTitle]}>{title}</Text>
          {!!subtitle && <Text style={[styles.cardSub, admin && { color:'#456579', fontSize:13, lineHeight:19 }]}>{subtitle}</Text>}
        </View>
        <Text style={[styles.arrow, admin && { color:ADMIN_ORANGE, fontWeight:'900' },usePremium && tile && premiumLayout.tileArrow]}>›</Text>
      </TouchableOpacity>
    );
  };

  const Header = ({ title, admin = false }) => {
    const useHero = premiumActive && !admin && (page === 'panel' || ['outstation','hotelService','parcel'].includes(page));
    if (useHero) return (
      <ImageBackground source={premiumHeroImage} resizeMode="cover" style={premiumLayout.hero}>
        <View style={premiumLayout.heroShade} />
        <View style={premiumLayout.heroContent}>
          <Text style={premiumLayout.heroTitle}>{title}</Text>
          <Text style={premiumLayout.heroSub}>{t.tagline}</Text>
        </View>
      </ImageBackground>
    );
    return (
      <View style={[styles.header, admin && { backgroundColor:ADMIN_SKY, borderRadius:20, borderBottomWidth:6, borderBottomColor:ADMIN_ORANGE, padding:20, elevation:5, shadowColor:ADMIN_DEEP, shadowOpacity:0.14, shadowRadius:8, shadowOffset:{width:0,height:3} }]}>
        <Text style={[styles.headerTitle, admin && { fontSize:24, fontWeight:'900' }]}>{admin ? '🏔️ ' : ''}{title}</Text>
        <Text style={styles.headerSub}>{admin ? 'DEV BHOOMI SAFAR (D-SAFAR) · Secure Administration' : t.tagline}</Text>
      </View>
    );
  };

  const insuranceTargetNotice = () => <View style={styles.infoBox}>
    <Text style={styles.cardTitle}>{lang==='hi'?'यात्री बीमा (प्रस्तावित)':'Passenger insurance (proposed)'}</Text>
    {launchCommerceSettings?.insurance_target_inr?<Text style={styles.cardSub}>{lang==='hi'?'नाम दर्ज हर यात्री के लिए प्रस्तावित कवर':'Proposed cover per named passenger'}: ₹{Number(launchCommerceSettings.insurance_target_inr).toLocaleString('en-IN')}</Text>:null}
    <Text style={styles.cardSub}>{lang==='hi'?'अभी वैध पॉलिसी जारी नहीं है। वास्तविक बीमाकर्ता पुष्टि से पहले कवर सक्रिय नहीं माना जाएगा और कोई बीमा प्रीमियम नहीं लिया जा रहा है।':'No active policy has been issued. Coverage requires actual insurer confirmation; no insurance premium is being collected.'}</Text>
  </View>;
  // Round-trip sharing is two independently reservable driver-published departures.
  const TripTypePreview = ({allowRound = true}) => {
    const round = allowRound && form.trip_type === 'round';
    const select = type => {
      setForm(old => ({...old, trip_type:type, sharing_searched:false, ...(type==='one_way'?{return_date:'',return_time:''}:{})}));
      setSharingSeatTrip(null); setSharingSeatMap([]); setSharingSelectedSeatCodes([]); setSharingReturnSeatMap([]); setSharingReturnSeatCodes([]); setSharingPassengerDetails({});
    };
    return <View style={premiumLayout.formGroup}>
      <View style={premiumLayout.tripTabs}>
        <TouchableOpacity testID="dsafar-one-way" accessibilityLabel={lang==='hi'?'एक तरफ़':'One Way'} accessibilityRole="tab" accessibilityState={{selected:!round}} onPress={()=>select('one_way')} style={[premiumLayout.tripTab,!round&&premiumLayout.tripTabSelected]}>
          <MaterialCommunityIcons name="arrow-right" size={19} color={!round?premium.sky:premium.muted}/>
          <Text style={premiumLayout.tripText}>{lang==='hi'?'एक तरफ़':'One Way'}</Text>
        </TouchableOpacity>
        <TouchableOpacity testID="dsafar-round-trip" accessibilityLabel={lang==='hi'?'आना-जाना':'Round Trip'} disabled={!allowRound} accessibilityRole="tab" accessibilityState={{selected:round,disabled:!allowRound}} onPress={()=>select('round')} style={[premiumLayout.tripTab,round&&premiumLayout.tripTabSelected]}>
          <MaterialCommunityIcons name="swap-horizontal" size={19} color={round?premium.sky:premium.muted}/>
          <Text style={premiumLayout.tripText}>{lang==='hi'?'आना-जाना':'Round Trip'}</Text>
          {!allowRound?<Text style={premiumLayout.tripDisabled}>{lang==='hi'?'शीघ्र शुरू होगा':'Coming soon'}</Text>:null}
        </TouchableOpacity>
      </View>
      <Text style={styles.cardSub}>{round?(page==='personal'?(lang==='hi'?'पूरी गाड़ी जाने से वापस आने तक आपके लिए आरक्षित रहेगी।':'The whole vehicle is reserved from departure until return.'):(lang==='hi'?'जाने और लौटने के समय ड्राइवर प्रकाशित करता है। दोनों दिशाओं की सीट अलग बुक होगी।':'The driver publishes both departures. Each direction has separate seat availability and booking.')):(lang==='hi'?'एक तरफ़ की यात्रा बुक करें।':'One-way bookings are available now.')}</Text>
    </View>;
  };

  // The public route form does not require a session. Fetching actual trips does.
  const confirmSharingSearchService = async () => {
    const rows = await getPlatformServiceSettings();
    if (Array.isArray(rows) && rows.length) setPlatformServices(rows);
    if (!Array.isArray(rows) || !rows.some(row => row.service_key === 'sharing_taxi' && row.enabled === true)) {
      Alert.alert(lang === 'hi' ? 'सेवा शीघ्र शुरू होगी' : 'Coming soon', lang === 'hi' ? 'शेयरिंग टैक्सी सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।' : 'Sharing taxi service will be available soon on Devbhoomi Safar.');
      return false;
    }
    return true;
  };
  const openSharingSearch = () => runBusy(async () => {
    if (role !== 'customer') throw friendlyError('denied');
    if (!(await confirmSharingSearchService())) return;
    setRemoteItems([]);
    setSharingSeatTrip(null);
    setSharingSeatMap([]);
    setSharingReturnSeatMap([]);setSharingReturnSeatCodes([]);
    setSharingSelectedSeatCodes([]);
    setSharingPassengerDetails({});
    go('sharingSearch', {trip_type:form.trip_type || 'one_way'});
  });
  const searchSharingRoute = () => runBusy(async () => {
    if (!String(form.pickup || '').trim() || !String(form.drop || '').trim() || !form.date) throw friendlyError('sharing_search_required');
    const requestedDate = new Date(`${form.date}T00:00:00`);
    if (Number.isNaN(requestedDate.getTime()) || requestedDate < new Date(new Date().setHours(0,0,0,0))) throw new Error('यात्रा की तारीख आज या भविष्य की रखें।');
    if (form.trip_type==='round' && (!form.return_date || form.return_date<form.date)) throw new Error(lang==='hi'?'वापसी की तारीख जाने की तारीख या उसके बाद रखें।':'Choose a return date on or after departure.');
    if (role !== 'customer') throw friendlyError('denied');
    if (!(await confirmSharingSearchService())) return;
    const { data: authSnapshot, error: authError } = await supabase.auth.getSession();
    if (authError) throw authError;
    if (!authSnapshot?.session?.user) throw friendlyError('login');
    // The backend also verifies the current authenticated user before its trip RPC.
    const rows = form.trip_type === 'round' ? await getAvailableSharingRoundTrips() : await getAvailableSharedTrips();
    setRemoteItems(rows || []);
    setForm(old => ({ ...old, sharing_searched: true }));
    setSharingSeatTrip(null);
    setSharingSeatMap([]);
    setSharingReturnSeatMap([]);setSharingReturnSeatCodes([]);
    setSharingSelectedSeatCodes([]);
  });

  const renderForm = () => {
    let fields = [];
    if (page === 'demoMode') return <DemoMode onExit={() => go('home')} />;
    if (page === 'register' && role === 'driver') return <DriverRegistration
      lang={lang} load={getMyDriverRegistrationSnapshot}
      submit={async input=>{if(hotelActionRef.current||busy)throw new Error('Registration is already submitting.');hotelActionRef.current=true;setBusy(true);try{return await submitMyCompleteDriverRegistration(input,extractRcOcrFields);}finally{hotelActionRef.current=false;setBusy(false);}}}
      pickExpiry={(key,value,onChange)=>openNativeDateTimePicker(key,value,true,onChange)}
      onComplete={snapshot=>{setDriverProfile(snapshot.driver);setOwnedVehicles(snapshot.vehicles);setDriverDocumentRows(snapshot.documents);setRoleItems(snapshot.documents);go('panel');Alert.alert(lang==='hi'?'पंजीकरण जमा':'Registration submitted',lang==='hi'?'सभी आवश्यक दस्तावेज़ Devbhoomi Safar को जाँच के लिए भेजे गए हैं।':'All required documents were submitted for Devbhoomi Safar review.');}}/>;
    if(page==='register' && role==='hotel') return <HotelRegistration lang={lang} form={form} setForm={setForm} renderField={renderField}
      load={()=>getMyHotelRegistrationSnapshot({previews:true})}
      submit={async input=>{if(hotelActionRef.current||busy)throw new Error('Registration is already submitting.');hotelActionRef.current=true;setBusy(true);try{return await submitMyCompleteHotelRegistration(input);}finally{hotelActionRef.current=false;setBusy(false);}}}
      onComplete={snapshot=>{setOwnedHotels(snapshot.hotels);setHotelDocumentRows(snapshot.documents);setHotelPhotoRows(snapshot.images);go('panel');Alert.alert(lang==='hi'?'होटल पंजीकरण जमा':'Hotel registration submitted',lang==='hi'?'होटल, कमरे, फोटो और आवश्यक दस्तावेज़ Devbhoomi Safar को जाँच के लिए भेजे गए हैं।':'Property, rooms, photos and required documents were submitted for Devbhoomi Safar review.');}}/>;
    const adminPagePermission = {
      approvalsList:'approvals', driverDocumentReviewList:'driverDocumentReview', driverVehicleReviewList:'driverVehicleReview',
      seatLayoutsList:'seatLayouts', vehicleOwnerReviewList:'vehicleOwnerReview', hotelPhotoReviewList:'hotelPhotoReview',
      hotelDocumentReviewList:'hotelDocumentReview', faresList:'fares', routeFaresList:'routeFares', bookingsList:'bookings',
      complaintsList:'complaints', usersList:'users', adsList:'ads', adminUsersList:'adminUsers', serviceAreasList:'serviceAreas',
      tourPackagesList:'tourPackages', tourismDestinationsList:'tourismDestinations',
      parcelBookingsList:'parcelBookings', safetyList:'safety', documentExpiryList:'documentExpiry',
      sharingBookingsList:'sharingBookings', driverManagementList:'driverManagement', vehicleManagementList:'vehicleManagement',
      hotelManagementList:'hotelManagement', auditLogsList:'auditLogs', partnerRulesList:'rules', tourPackageForm:'tourPackages',
      tourismDestinationForm:'tourismDestinations', financialManagement:'financialManagement',
      paymentGateway:'paymentGateway', partnerSubscriptions:'partnerSubscriptions', subscriptionPayments:'subscriptionPayments',
      settings:'settings', fares:'fares', ads:'ads', serviceControls:'serviceControls'
    };
    const requiredAdminSection = adminPagePermission[page];
    if (role === 'admin' && requiredAdminSection && !adminMenuAllowed(requiredAdminSection)) {
      return <View style={styles.infoBox}><Text style={styles.infoText}>इस Admin स्क्रीन को खोलने की अनुमति आपके खाते को नहीं है।</Text></View>;
    }
    if (page === 'adminMessages') {
      if (role !== 'admin' || !adminMenuAllowed('adminMessages')) return <View style={styles.infoBox}><Text style={styles.infoText}>इस Admin कार्य के लिए केवल Owner Admin को अनुमति है।</Text></View>;
      const sendAdminMessage = () => {
        if (busy || adminMessageSendLock.current) return;
        const audience = adminMessageAudience, phone = adminMessagePhone.trim(), title = adminMessageTitle.trim(), body = adminMessageBody.trim();
        if (!title || !body) {
          Alert.alert(lang === 'hi' ? 'शीर्षक और संदेश लिखें' : 'Enter a title and message');
          return;
        }
        if (audience === 'customer' && !/^(?:\+?91|0)?[0-9]{10}$/.test(phone.replace(/[\s()-]/g,''))) {
          Alert.alert(lang === 'hi' ? 'सही पंजीकृत मोबाइल नंबर लिखें' : 'Enter a valid registered mobile number');
          return;
        }
        adminMessageSendLock.current = true;
        const execute = () => {
          void runBusy(async () => {
            const count = await adminSendPartnerMessage(audience,phone,title,body);
            Alert.alert(count > 0 ? (lang === 'hi' ? 'संदेश भेज दिया गया' : 'Message sent') : (lang === 'hi' ? 'कोई प्राप्तकर्ता नहीं मिला' : 'No recipients found'), `${count} ${lang === 'hi' ? 'खातों के ऐप में सूचना दर्ज हुई। फोन पर Push पहुँचने की स्थिति अलग है।' : 'account(s) have an inbox notification. Phone push delivery is separate.'}`);
            if (count > 0) { setAdminMessagePhone(''); setAdminMessageTitle(''); setAdminMessageBody(''); }
          }).finally(() => { adminMessageSendLock.current = false; });
        };
        if (audience === 'all_customers') {
          Alert.alert(lang === 'hi' ? 'सभी Customers को संदेश?' : 'Message all Customers?', lang === 'hi' ? 'यह संदेश सभी सक्रिय पंजीकृत Customers के Notifications में जाएगा।' : 'This message will appear in Notifications for all active registered customers.', [
            {text:lang === 'hi' ? 'रद्द करें' : 'Cancel', style:'cancel', onPress:() => { adminMessageSendLock.current = false; }},
            {text:lang === 'hi' ? 'संदेश भेजें' : 'Send', onPress:execute}
          ], {cancelable:false});
        } else execute();
      };
      return <View style={{backgroundColor:'#fff',borderRadius:12,padding:14,marginBottom:14,borderWidth:1,borderColor:'#DCE7EF'}}>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Admin Message Center</Text>
        <Text style={styles.cardSub}>{lang === 'hi' ? 'Customer, Driver या Hotel Owner को निजी संदेश भेजें, या किसी पूरे समूह को एक साथ संदेश भेजें।' : 'Send a private message to a Customer, Driver or Hotel Owner, or message an entire group.'}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:6,marginBottom:8}}>
          {[['all_drivers','सभी Drivers','All Drivers'],['all_hotels','सभी Hotel Owners','All Hotel Owners'],['all_customers','सभी Customers','All Customers'],['driver','एक Driver','One Driver'],['hotel','एक Hotel Owner','One Hotel Owner'],['customer','एक Customer','One Customer']].map(([value,hi,en]) => <Button key={value} title={(adminMessageAudience===value?'✓ ':'')+(lang === 'hi' ? hi : en)} color={adminMessageAudience===value?'#1769AA':'#667788'} onPress={() => { if (busy || adminMessageSendLock.current) return; setAdminMessageAudience(value); setAdminMessagePhone(''); }} />)}
        </View>
        {['driver','hotel','customer'].includes(adminMessageAudience) ? <TextInput fieldTitle={lang==='hi'?"प्राप्तकर्ता का मोबाइल":"Recipient mobile"} style={styles.input} value={adminMessagePhone} onChangeText={setAdminMessagePhone} keyboardType="phone-pad" placeholder={lang==='hi'?"जैसे: 98•••••••• (10 अंक)":"E.g. 98•••••••• (10 digits)"} placeholderTextColor={FORM_HINT_COLOR} editable={!busy} /> : null}
        <TextInput fieldTitle={lang==='hi'?"संदेश का शीर्षक":"Message title"} style={styles.input} value={adminMessageTitle} onChangeText={setAdminMessageTitle} maxLength={120} placeholder={lang==='hi'?"जैसे: दस्तावेज़ अपडेट करें":"E.g. Please update your documents"} placeholderTextColor={FORM_HINT_COLOR} editable={!busy} />
        <TextInput fieldTitle={lang==='hi'?"संदेश का विवरण":"Message body"} style={[styles.input,{minHeight:100,textAlignVertical:'top'}]} value={adminMessageBody} onChangeText={setAdminMessageBody} multiline maxLength={2000} placeholder={lang==='hi'?"जैसे: अपना Fitness Certificate 7 दिन में अपडेट करें।":"E.g. Please update your fitness certificate within 7 days."} placeholderTextColor={FORM_HINT_COLOR} editable={!busy} />
        <Button title={lang === 'hi' ? 'संदेश भेजें' : 'Send Message'} onPress={sendAdminMessage} />
        <Text style={styles.cardSub}>{lang === 'hi' ? 'संदेश ऐप के Notifications में सुरक्षित रहेगा। फोन Push पंजीकरण, अनुमति और सर्वर डिलीवरी पर निर्भर है; SMS/WhatsApp नहीं जाएगा।' : 'Saved to in-app Notifications. Phone push depends on registration, permission and server delivery; no SMS/WhatsApp.'}</Text>
      </View>;
    }
    if (page === 'notifications') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'मेरी सूचनाएँ' : 'My Notifications'}</Text>
        <Text style={styles.cardSub}>{lang === 'hi' ? `अपठित सूचनाएँ: ${notificationUnreadCount}` : `Unread notifications: ${notificationUnreadCount}`}</Text>
        {sessionUser?.id && ['android','ios'].includes(Platform.OS) ? <View style={styles.infoBox}>
          <Text style={styles.cardTitle}>{lang === 'hi' ? 'फोन पर सूचनाएँ' : 'Phone notifications'}</Text>
          <Text style={styles.cardSub}>{pushState.userId === sessionUser.id && pushState.status === 'registered'
            ? (lang === 'hi' ? 'इस फोन का पंजीकरण हो गया है। Push delivery का परीक्षण बाकी है।' : 'This phone is registered. Push delivery is not yet tested.')
            : pushState.userId === sessionUser.id && pushState.status === 'denied'
              ? (lang === 'hi' ? 'फोन की Settings में Notification अनुमति दें।' : 'Allow notifications in your phone settings.')
              : pushState.userId === sessionUser.id && pushState.status === 'retry'
                ? (lang === 'hi' ? 'पंजीकरण या हटाने की पुष्टि नहीं मिली। फिर प्रयास करें।' : 'Registration or removal could not be confirmed. Try again.')
                : (lang === 'hi' ? 'इस खाते के लिए फोन की सूचना अनुमति चालू करें।' : 'Enable phone notifications for this account.')}</Text>
          <Button title={lang === 'hi' ? 'फोन की सूचनाएँ चालू करें' : 'Enable phone notifications'} onPress={() => runBusy(async () => {
            const userId = sessionUser.id;
            const status = await pushRegistration.refresh(userId, { requestPermission:true, force:true });
            setPushState({ userId, status });
          })} disabled={busy} />
          <Button title={lang === 'hi' ? 'इस फोन की सूचनाएँ बंद करें' : 'Disable phone notifications on this device'} color="#64748B" onPress={() => runBusy(async () => {
            const userId = sessionUser.id;
            const status = await pushRegistration.revoke(userId);
            setPushState({ userId, status });
          })} disabled={busy} />
        </View> : null}
        <Button title={lang === 'hi' ? 'सूचनाएँ Refresh करें' : 'Refresh notifications'} onPress={() => runBusy(async () => {
          const rows = await getMyNotifications();
          setNotificationRows(rows || []);
          setNotificationUnreadCount(await getMyUnreadNotificationCount());
        })} />
        {(notificationRows || []).map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{role === 'admin' ? (row.title || (lang === 'hi' ? 'नई सूचना' : 'New notification')) : publicBrandMessage(row.title || (lang === 'hi' ? 'नई सूचना' : 'New notification'))}</Text>
          <Text style={styles.cardSub}>{role === 'admin' ? (row.body || '') : publicBrandMessage(row.body || '')}</Text>
          <Text style={styles.cardSub}>{row.created_at ? new Date(row.created_at).toLocaleString() : ''}</Text>
          {!row.read_at ? <Button title={lang === 'hi' ? 'पढ़ लिया' : 'Mark as read'} onPress={() => runBusy(async () => {
            await markMyNotificationRead(row.id);
            setNotificationRows(old => old.map(item => item.id === row.id ? { ...item, read_at: new Date().toISOString() } : item));
            if (!row.read_at) setNotificationUnreadCount(old => Math.max(0, old - 1));
          })} /> : <Text style={styles.cardSub}>{lang === 'hi' ? 'पढ़ी गई' : 'Read'}</Text>}
          {row.entity_type?.startsWith('shared_taxi') ? <Button title={lang === 'hi' ? 'संबंधित बुकिंग / ट्रिप देखें' : 'View related booking / trip'} onPress={() => { if (role === 'driver') runBusy(async () => { if (!row.read_at) await markMyNotificationRead(row.id); const rows = await getMySharingTrips(); setSharingDriverTrips(rows || []); setPage('rides'); setNotificationRows(old => old.map(item => item.id === row.id ? { ...item, read_at: new Date().toISOString() } : item)); setNotificationUnreadCount(await getMyUnreadNotificationCount()); }); else { if (!row.read_at) runBusy(async () => { await markMyNotificationRead(row.id); setNotificationRows(old => old.map(item => item.id === row.id ? { ...item, read_at: new Date().toISOString() } : item)); setNotificationUnreadCount(await getMyUnreadNotificationCount()); }); loadHistory(); } }} /> : null}
        </View>)}
        {!notificationRows.length ? <Text style={styles.empty}>{lang === 'hi' ? 'अभी कोई सूचना नहीं है।' : 'No notifications yet.'}</Text> : null}
      </>;
    }
    if (page === 'serviceControls') {
      const serviceLabels = {
        hotel: 'Hotel Booking / होटल बुकिंग', tour_packages: 'Tour Packages / टूर पैकेज',
        local_taxi: 'Local Taxi / लोकल टैक्सी', outstation_taxi: 'Outstation Taxi / आउटस्टेशन टैक्सी', sharing_taxi: 'Sharing Taxi / शेयरिंग टैक्सी',
        parcel: 'Parcel Service / पार्सल सेवा'
      };
      const visibleServices = platformServices.filter(service => ['hotel','tour_packages','local_taxi','outstation_taxi','sharing_taxi','parcel'].includes(service.service_key));
      const enabledCount = visibleServices.filter(service => service.enabled).length;
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:20, padding:16, marginBottom:14, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE }}>
          <Text style={{ color:'#FFFFFF', fontSize:20, fontWeight:'900' }}>⚙️ Platform Services</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>मुख्य सेवाओं का ON / OFF नियंत्रण</Text>
          <Text style={{ color:'#FFFFFF', fontSize:12, lineHeight:19, marginTop:10 }}>यहाँ हर मुख्य सेवा ON/OFF करें। बदलाव Customer Home Page और Booking पर लागू होगा।</Text>
          <View style={{ flexDirection:'row', gap:8, marginTop:12 }}>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#587184', fontSize:10, fontWeight:'700' }}>कुल सेवाएँ</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{visibleServices.length}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#247747', fontSize:10, fontWeight:'700' }}>चालू</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{enabledCount}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#B3261E', fontSize:10, fontWeight:'700' }}>बंद</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{visibleServices.length-enabledCount}</Text></View>
          </View>
        </View>
        {visibleServices.map(service => <View key={service.service_key} style={{ backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderRadius:17, padding:14, marginBottom:12, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.05, shadowRadius:4, shadowOffset:{width:0,height:2} }}>
          <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between', marginBottom:10 }}>
            <View style={{ flex:1, paddingRight:8 }}><Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900' }}>{serviceLabels[service.service_key] || service.service_key}</Text><Text style={{ color:'#718596', fontSize:10, marginTop:3 }}>SERVICE CONTROL · {service.service_key.toUpperCase()}</Text></View>
            <View style={{ backgroundColor:service.enabled?'#E7F6ED':'#FCECEC', borderRadius:10, paddingHorizontal:9, paddingVertical:6 }}><Text style={{ color:service.enabled?'#247747':'#B3261E', fontSize:10, fontWeight:'900' }}>{service.enabled ? '● चालू / ON' : '● बंद / OFF'}</Text></View>
          </View>
          <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'800', marginBottom:6 }}>ग्राहक को दिखने वाला संदेश</Text>
          <TextInput style={[styles.input,{backgroundColor:'#F9FCFE'}]} value={service.customer_message || ''} placeholder={lang==='hi'?"जैसे: सेवा जल्द शुरू होगी":"E.g. Coming soon"} onChangeText={value => setPlatformServices(old => old.map(row => row.service_key === service.service_key ? {...row,customer_message:value} : row))} />
          <Button title="संदेश सेव करें / Save Message" color={ADMIN_SKY} onPress={() => runBusy(async () => {
            const updated = await setAdminPlatformService(service.service_key,service.enabled,service.customer_message || '');
            setPlatformServices(old => old.map(row => row.service_key === service.service_key ? updated : row));
            Alert.alert('सेव हो गया','ग्राहक संदेश अपडेट हो गया।');
          })} />
          <Button title={service.enabled ? 'सेवा बंद करें / Turn OFF' : 'सेवा चालू करें / Turn ON'} color={service.enabled ? '#B3261E' : GREEN} onPress={() => {
            const next = !service.enabled;
            Alert.alert(next ? 'सेवा चालू करें?' : 'सेवा बंद करें?', `${serviceLabels[service.service_key] || service.service_key} ${next ? 'चालू' : 'बंद'} होगी।`, [
              {text:'रद्द करें',style:'cancel'},
              {text:'पुष्टि करें',onPress:() => runBusy(async () => {
                const updated = await setAdminPlatformService(service.service_key,next,service.customer_message || '');
                setPlatformServices(old => old.map(row => row.service_key === service.service_key ? updated : row));
                Alert.alert('सेव हो गया', `${serviceLabels[service.service_key] || service.service_key}: ${next ? 'ON' : 'OFF'}`);
              })}
            ]);
          }} />
        </View>)}
        <Button title="↻ Settings Refresh करें" onPress={() => runBusy(async () => setPlatformServices(await getPlatformServiceSettings() || []))} />
      </>;
    }
    if (page === 'adminDashboard') {
      const customers = adminSummary?.customer_metrics;
      const booking = adminSummary?.booking_metrics;
      const drivers = adminSummary?.driver_metrics;
      const hotels = adminSummary?.hotel_metrics;
      const parcels = adminSummary?.parcel_metrics;
      const tourPackages = adminSummary?.tour_package_metrics;
      const complaints = adminSummary?.complaint_metrics;
      const metricCard = (key, title, value, subtitle, icon, section) => (
        <TouchableOpacity key={key} activeOpacity={0.84} onPress={section ? () => loadAdminSection(section) : undefined}
          style={{ width:'48.5%', minHeight:108, backgroundColor:'#FFFFFF', borderRadius:15, borderWidth:1, borderColor:'#DCE7EF', borderTopWidth:3, borderTopColor:ADMIN_ORANGE, padding:11, marginBottom:9, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }}>
          <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between' }}>
            <View style={{ width:34, height:34, borderRadius:11, backgroundColor:'#E8F5FD', alignItems:'center', justifyContent:'center' }}><Text style={{ fontSize:19 }}>{icon || '📊'}</Text></View>
            <Text style={{ color:ADMIN_ORANGE, fontSize:22, fontWeight:'900' }}>›</Text>
          </View>
          <Text style={{ color:'#426176', fontSize:11, fontWeight:'700', marginTop:8 }}>{title}</Text>
          <Text style={{ color:ADMIN_DEEP, fontSize:23, fontWeight:'900', marginTop:1 }}>{value ?? '—'}</Text>
          {!!subtitle && <Text numberOfLines={2} style={{ color:'#718596', fontSize:9, marginTop:2 }}>{subtitle}</Text>}
        </TouchableOpacity>
      );
      const metricGrid = items => <View style={{ flexDirection:'row', flexWrap:'wrap', justifyContent:'space-between', alignItems:'stretch' }}>{items}</View>;
      const sectionHeading = title => <Text style={[styles.sectionTitle,{fontSize:16,marginTop:12,marginBottom:9}]}>{title}</Text>;
      const alertCard = (title, detail, buttonTitle, action, danger=false) => (
        <View style={{ backgroundColor:danger?'#FFF0EF':'#FFF7ED', borderColor:danger?'#F2B8B3':'#F4C995', borderWidth:1, borderRadius:15, padding:13, marginBottom:10 }}>
          <Text style={{ color:danger?'#9E2525':'#8A4B12', fontSize:15, fontWeight:'900' }}>{title}</Text>
          <Text style={{ color:'#704E2A', fontSize:11, marginTop:4 }}>{detail}</Text>
          {!!buttonTitle && <Button title={buttonTitle} color={danger?'#C62828':ADMIN_ORANGE} onPress={action} />}
        </View>
      );
      return <>
        <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between', marginBottom:10 }}>
          <View style={{ flex:1 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:21, fontWeight:'900' }}>Admin Dashboard</Text>
            <Text style={{ color:'#607D91', fontSize:12, marginTop:2 }}>प्रशासन की लाइव स्थिति / Live Operations</Text>
          </View>
          <TouchableOpacity accessibilityRole="button" onPress={() => loadAdminSection('dashboard')} style={{ backgroundColor:'#E8F5FD', borderRadius:12, paddingHorizontal:12, paddingVertical:9 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'900' }}>↻ Refresh</Text>
          </TouchableOpacity>
        </View>
        <View style={{ backgroundColor:ADMIN_SKY, borderColor:ADMIN_ORANGE, borderBottomWidth:4, borderWidth:1, borderRadius:19, padding:16, marginBottom:12, elevation:4, shadowColor:ADMIN_DEEP, shadowOpacity:0.12, shadowRadius:7, shadowOffset:{width:0,height:3} }}>
          <Text style={{ color:'#FFFFFF', fontWeight:'900', fontSize:18 }}>🏔️ DEV BHOOMI SAFAR</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:5, fontWeight:'700' }}>{adminSummary?.generated_at ? 'अंतिम अपडेट: ' + new Date(adminSummary.generated_at).toLocaleString('en-IN') : 'Live database summary'}</Text>
          <Text style={{ color:'#FFFFFF', fontSize:11, marginTop:4 }}>दिन की गणना: Asia/Kolkata</Text>
        </View>

        {sectionHeading('📊 मुख्य आँकड़े / Overview')}
        {booking ? metricGrid([
          metricCard('booking-total','कुल Taxi Bookings',booking.total,'सभी Taxi records','🚕','bookings'),
          metricCard('booking-today','आज की बुकिंग',booking.today,'आज 00:00 से अभी तक','📅','bookings'),
          metricCard('booking-active','Active Bookings',booking.active,'Accepted और Ongoing','🚖','bookings'),
          metricCard('booking-pending','Pending Bookings',booking.pending,'आवंटन / निर्णय बाकी','⏳','bookings'),
          metricCard('booking-completed','Completed',booking.completed,'सफलतापूर्वक पूरी','✅','bookings'),
          metricCard('booking-cancelled','Cancelled',booking.cancelled,'रद्द की गई बुकिंग','↩️','bookings')
        ]) : <Text style={styles.cardSub}>Booking आँकड़ों के लिए अनुमति आवश्यक है।</Text>}
        {customers ? metricGrid([
          metricCard('customers-total','कुल Customers',customers.total,'Registered profiles','👥','users'),
          metricCard('customers-active','Active Customers',customers.active,'Active accounts','🟢','users'),
          metricCard('customers-blocked','Blocked Customers',customers.blocked,'Block किए गए accounts','⛔','users'),
          metricCard('customers-suspended','Suspended Customers',customers.suspended,'अस्थायी रूप से रोके गए','⚠️','users')
        ]) : null}

        {sectionHeading('🚕 संचालन प्रबंधन / Operations')}
        {drivers ? metricGrid([
          metricCard('drivers-total','कुल Driver',drivers.total,'Registered profiles','🚘','driverManagement'),
          metricCard('drivers-online','Online Driver',drivers.online,'अभी online','🟢','driverManagement'),
          metricCard('drivers-offline','Offline Driver',drivers.offline,'अभी offline','⚪','driverManagement'),
          metricCard('drivers-pending','Approval Pending',drivers.pending_approval,'Admin verification बाकी','📄','driverManagement'),
          metricCard('drivers-approved','Approved Driver',drivers.approved,'Booking eligible','✅','driverManagement'),
          metricCard('drivers-rejected','Rejected Driver',drivers.rejected,'अस्वीकृत आवेदन','❌','driverManagement'),
          metricCard('drivers-suspended','Suspended Driver',drivers.suspended,'निलंबित accounts','⚠️','driverManagement')
        ]) : null}
        {hotels ? metricGrid([
          metricCard('hotels-total','कुल Hotel',hotels.total,'Registered properties','🏨','hotelManagement'),
          metricCard('hotels-approved','Approved Hotels',hotels.approved,'स्वीकृत properties','✅','hotelManagement'),
          metricCard('hotels-pending','Hotel Pending',hotels.pending_approval,'Admin review बाकी','📑','hotelManagement'),
          metricCard('hotels-rejected','Rejected Hotels',hotels.rejected,'अस्वीकृत properties','❌','hotelManagement'),
          metricCard('hotels-suspended','Suspended Hotels',hotels.suspended,'निलंबित properties','⚠️','hotelManagement')
        ]) : null}
        {parcels ? metricGrid([
          metricCard('parcels-total','Parcel Bookings',parcels.total,'सभी दर्ज records','📦','parcelBookings'),
          metricCard('parcels-pending','Pending Parcels',parcels.pending,'Admin/Driver action बाकी','⏳','parcelBookings')
        ]) : null}
        {tourPackages ? metricGrid([
          metricCard('tour-packages-total','Tour Packages',tourPackages.total,'कुल packages','🧭','tourPackages'),
          metricCard('tour-packages-active','Active Packages',tourPackages.active,'Approved और active','✅','tourPackages'),
          metricCard('tour-packages-pending','Pending Packages',tourPackages.pending_approval,'Approval बाकी','⏳','tourPackages'),
          metricCard('tour-packages-inactive','Inactive Packages',tourPackages.inactive,'वर्तमान में inactive','⚪','tourPackages')
        ]) : null}
        {adminSummary?.sharing_metrics ? metricGrid([
          metricCard('sharing-bookings','Sharing Bookings',adminSummary.sharing_metrics.total_bookings,'Customer booking records','🪑','sharingBookings'),
          metricCard('sharing-pending','Pending Sharing',adminSummary.sharing_metrics.pending_bookings,'निर्णय बाकी','⏳','sharingBookings'),
          metricCard('sharing-trips','Published Trips',adminSummary.sharing_metrics.total_trips,'Driver routes','🚐','sharingBookings'),
          metricCard('sharing-active-trips','Active Trips',adminSummary.sharing_metrics.active_trips,'अभी चल रहे / खुले routes','🟢','sharingBookings'),
          metricCard('sharing-seats','Available Seats',adminSummary.sharing_metrics.available_seats,'वर्तमान seat inventory','💺','sharingBookings')
        ]) : null}
        {complaints ? metricGrid([
          metricCard('complaints-total','कुल शिकायतें',complaints.total,'सभी दर्ज शिकायतें','📣','complaints'),
          metricCard('complaints-open','Open Complaints',complaints.open,'जिन पर कार्रवाई बाकी है','⏳','complaints'),
          metricCard('complaints-resolved','Resolved Complaints',complaints.resolved,'समाधान / बंद','✅','complaints')
        ]) : null}

        {adminSummary?.finance_metrics ? <>
          {sectionHeading('💳 वित्तीय स्थिति / Finance')}
          {metricGrid([
            metricCard('finance-booking-today','आज का Paid Booking Amount','₹' + Number(adminSummary.finance_metrics.paid_booking_amount_today || 0).toLocaleString('en-IN',{maximumFractionDigits:2}),'आज प्राप्त booking payments','💰','financialManagement'),
            metricCard('finance-subscription-today','आज की Subscription आय','₹' + Number(adminSummary.finance_metrics.paid_subscription_amount_today || 0).toLocaleString('en-IN',{maximumFractionDigits:2}),'आज दर्ज paid subscriptions','🧾','financialManagement'),
            metricCard('finance-pending','Pending Payments',adminSummary.finance_metrics.pending_payment_count ?? 0,'Payment reconciliation बाकी','⏳','financialManagement'),
            metricCard('finance-failed','Failed Payments',adminSummary.finance_metrics.failed_payment_count ?? 0,'Payment status जाँचें','⚠️','financialManagement')
          ])}
        </> : null}

        {sectionHeading('⚠️ अलर्ट और सुरक्षा / Alerts')}
        {booking && Number(booking.stuck_pending_over_15m || 0)>0 ? alertCard('अटकी हुई बुकिंग: ' + booking.stuck_pending_over_15m,'15 मिनट से अधिक Pending टैक्सी बुकिंग।','बुकिंग जाँचें',() => loadAdminSection('bookings'),true) : null}
        {complaints ? alertCard('खुली शिकायतें: ' + (complaints.open ?? 0),'Customer और partner शिकायतों की समीक्षा करें।','शिकायतें खोलें',() => loadAdminSection('complaints'),Number(complaints.open || 0)>0) : null}
        {Array.isArray(adminSummary?.document_expiry_alerts) ? alertCard('Document Expiry / Missing Dates: ' + adminSummary.document_expiry_alerts.length,'अगले 30 दिनों में समाप्त होने वाले और expiry date missing दस्तावेज़।','Document Review खोलें',() => loadAdminSection('documentExpiry'),adminSummary.document_expiry_alerts.length>0) : null}
        {adminSummary?.data_gaps && (adminSummary.data_gaps.sos_incident_table_available === false || adminSummary.data_gaps.document_expiry_dates_available === false) ? alertCard('कुछ Admin डेटा फ़ील्ड उपलब्ध नहीं हैं',(adminSummary.data_gaps.sos_incident_table_available === false ? 'SOS incident records उपलब्ध नहीं हैं। ' : '') + (adminSummary.data_gaps.document_expiry_dates_available === false ? 'Partner document expiry dates उपलब्ध नहीं हैं।' : ''),'',() => {},false) : null}

        {Array.isArray(adminSummary?.recent_activities) && adminAccess?.admin_level === 'owner' ? <>
          {sectionHeading('🧾 Recent Admin Activities · Owner Only')}
          {adminSummary.recent_activities.slice(0,5).map((activity,index) => <View key={activity.target_id || activity.created_at || index} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{String(activity.action || 'Activity').replace(/_/g,' ')}</Text>
            <Text style={styles.cardSub}>किसने किया: {activity.actor_name || activity.actor_id || 'Unknown'} · Target: {activity.target_type || '—'}</Text>
            <Text style={styles.cardSub}>समय: {activity.created_at ? new Date(activity.created_at).toLocaleString() : '—'}</Text>
          </View>)}
          {!adminSummary.recent_activities.length ? <Text style={styles.empty}>अभी कोई Admin activity दर्ज नहीं है।</Text> : null}
        </> : null}

        {sectionHeading('⚙️ Admin Tools')}
        {adminMenuAllowed('otpVerificationReport') ? <Card title="OTP / Call Verification Report" subtitle="Verification activity और failure audit" icon="🔐" onPress={() => loadAdminSection('otpVerificationReport')} /> : null}
        {adminMenuAllowed('auditLogs') ? <Card title="Audit Logs · Owner Only" subtitle="Admin activity history" icon="🧾" onPress={() => loadAdminSection('auditLogs')} /> : null}
      </>;
    }
    if (page === 'documentExpiryList') {
      const partnerLabels = { driver:'Driver', hotel_owner:'Hotel Owner' };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Partner Document Validity / दस्तावेज़ वैधता</Text>
        <Text style={styles.cardSub}>सभी जमा दस्तावेज़ यहाँ दिखेंगे। केवल जिन दस्तावेज़ों पर वास्तविक Expiry Date लागू होती है, उनके लिए tracking ON करें। Aadhaar, PAN, Live Photo जैसे non-expiring दस्तावेज़ों पर इसे OFF रखें। तारीख मूल दस्तावेज़ देखकर ही दर्ज करें।</Text>
        <Button title="Document List Refresh करें" color="#4267A5" onPress={() => loadAdminSection('documentExpiry')} />
        {(roleItems || []).map(item => {
          const applicableKey = `partner_expiry_applicable_${item.document_id}`;
          const dateKey = `partner_expiry_${item.document_id}`;
          const applicable = form[applicableKey] ?? item.expiry_applicable ?? false;
          return <View key={item.partner_type+'-'+item.document_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{partnerLabels[item.partner_type] || item.partner_type} · {item.document_type || 'Document'}</Text>
            <Text style={styles.cardSub}>Partner: {item.partner_name || '—'} · ID: {item.owner_id || '—'}</Text>
            <Text style={styles.cardSub}>Review: {item.review_status || '—'}</Text>
            <Text style={[styles.cardSub,{color:applicable && item.expires_on && Number(item.days_remaining)<0 ? '#B3261E' : applicable && (!item.expires_on || Number(item.days_remaining)<=30) ? '#A15C00' : '#5D7180'}]}>
              {!applicable ? 'Expiry tracking लागू नहीं है' : !item.expires_on ? 'Expiry Date अभी दर्ज नहीं है' : (Number(item.days_remaining)<0 ? `EXPIRED ${Math.abs(Number(item.days_remaining))} दिन पहले · ` : Number(item.days_remaining)===0 ? 'आज समाप्त · ' : `${item.days_remaining} दिन बाकी · `) + new Date(item.expires_on+'T00:00:00').toLocaleDateString()}
            </Text>
            <Button title={applicable ? 'Expiry लागू है · ON (बंद करने के लिए दबाएँ)' : 'Expiry लागू नहीं है · OFF (चालू करने के लिए दबाएँ)'} color={applicable ? '#A15C00' : '#4267A5'} onPress={() => update(applicableKey,!applicable)} />
            {applicable ? <>
              <Text style={styles.fieldLabel}>Expiry Date (YYYY-MM-DD)</Text>
              <TextInput style={styles.input} value={form[dateKey] ?? item.expires_on ?? ''} onChangeText={value => update(dateKey,value)} placeholder={lang==='hi'?"YYYY-MM-DD (जैसे: 2027-03-31)":"YYYY-MM-DD (e.g. 2027-03-31)"} />
            </> : null}
            <Button title="Expiry Setting सेव करें" onPress={() => runBusy(async () => {
              await setAdminPartnerDocumentExpiry(item.partner_type,item.document_id,applicable,applicable ? (form[dateKey] ?? item.expires_on ?? null) : null);
              setRoleItems(await getAdminDocumentExpiryAlerts(30) || []);
              update(applicableKey,undefined);
              update(dateKey,undefined);
              Alert.alert('Saved','Document expiry setting सुरक्षित रूप से अपडेट हो गई।');
            })} />
          </View>;
        })}
        {!roleItems?.length ? <Text style={styles.empty}>अभी कोई Partner Document record उपलब्ध नहीं है।</Text> : null}
      </>;
    }
    if (page === 'safetyList') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>SOS / Safety Incident Center</Text>
        <Text style={styles.cardSub}>यह सूची Customer और Driver द्वारा दर्ज SOS incident records दिखाती है। SOS फोन कॉल 112 पर अलग से जाती है। GPS विवरण तभी दिखेगा जब SOS के समय location capture हुई हो।</Text>
        <Button title="SOS Incidents Refresh करें" color="#4267A5" onPress={() => loadAdminSection('safety')} />
        {(roleItems || []).map(item => <View key={item.incident_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={[styles.cardTitle,{color:item.status === 'open' ? '#B3261E' : item.status === 'acknowledged' ? '#A15C00' : SUCCESS}]}>🆘 {String(item.status || 'open').toUpperCase()} · {item.incident_id}</Text>
          <Text style={styles.cardSub}>Reported by: {item.actor_role === 'driver' ? 'Driver' : 'Customer'} · Name: {item.driver_name || item.customer_name || '—'} · ID: {item.actor_id || item.customer_id || '—'}</Text>
          <Text style={styles.cardSub}>Mobile: {item.driver_phone || item.customer_phone || '—'} · Created: {item.created_at ? new Date(item.created_at).toLocaleString() : '—'}</Text>
          {item.driver_id ? <Text style={styles.cardSub}>Driver ID: {item.driver_id}</Text> : null}
          {item.vehicle_registration ? <Text style={styles.cardSub}>Vehicle: {item.vehicle_registration} · Owner: {item.owner_name || item.owner_id || '—'}</Text> : null}
          {item.trip_id ? <Text style={styles.cardSub}>Trip: {item.trip_id} · {item.trip_pickup || '—'} → {item.trip_drop_location || '—'} · Departure: {item.trip_departure_at ? new Date(item.trip_departure_at).toLocaleString() : '—'}</Text> : null}
          <Text style={styles.cardSub}>Booking: {item.booking_id || 'No booking linked'} · Source: {item.source || 'customer_sos'}</Text>
          {item.user_note ? <Text style={styles.cardSub}>SOS note: {item.user_note}</Text> : null}
          {item.location_latitude != null && item.location_longitude != null ? <>
            <Text style={styles.cardSub}>Location: {item.location_latitude}, {item.location_longitude} · Accuracy: {item.location_accuracy_meters ?? '—'} m</Text>
            <MapView provider={PROVIDER_GOOGLE} style={{ width:'100%', height:190, borderRadius:12, marginTop:8 }} region={{ latitude:Number(item.location_latitude), longitude:Number(item.location_longitude), latitudeDelta:0.012, longitudeDelta:0.012 }} loadingEnabled showsUserLocation={false} showsMyLocationButton={false}>
              <Marker coordinate={{ latitude:Number(item.location_latitude), longitude:Number(item.location_longitude) }} title="SOS Location" description={item.customer_name || 'Customer'} />
            </MapView>
            <Button title="SOS Location Google Maps में खोलें" onPress={() => Linking.openURL(`https://www.google.com/maps/search/?api=1&query=${item.location_latitude},${item.location_longitude}`)} />
          </> : <Text style={styles.cardSub}>SOS tap पर location permission उपलब्ध नहीं थी या location capture नहीं हुई।</Text>}
          {item.admin_note ? <Text style={styles.cardSub}>Admin note: {item.admin_note}</Text> : null}
          {(item.driver_phone || item.customer_phone) ? <Button title={item.actor_role === 'driver' ? 'Driver को Call करें' : 'Customer को Call करें'} color="#4267A5" onPress={() => Linking.openURL(`tel:${item.driver_phone || item.customer_phone}`)} /> : null}
          {['open','acknowledged'].includes(item.status) ? <>
            <Text style={styles.fieldLabel}>Admin Action Note (optional)</Text>
            <TextInput style={styles.input} value={form[`sos_note_${item.incident_id}`] || ''} onChangeText={value => update(`sos_note_${item.incident_id}`,value)} placeholder={lang==='hi'?"जैसे: सहायता भेजी, ग्राहक से संपर्क किया":"E.g. Help sent, customer contacted"} multiline />
            <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8 }}>
              {item.status === 'open' ? <Button title="Acknowledge" color="#A15C00" onPress={() => runBusy(async () => { await updateAdminSosIncident(item.incident_id,'acknowledged',form[`sos_note_${item.incident_id}`] || ''); setSosMonitorRefreshKey(k=>k+1); setRoleItems(await getAdminSosIncidents(100) || []); })} /> : null}
              {item.status === 'acknowledged' ? <>
                <Button title="112 पर कॉल करें" color="#B3261E" onPress={()=>Alert.alert('Emergency 112','स्थिति की पुष्टि होने पर 112 से संपर्क करें। यह केवल फोन डायलर खोलेगा; ऐप कॉल कनेक्ट होने की पुष्टि नहीं कर सकता।',[{text:'रद्द करें',style:'cancel'},{text:'112 डायलर खोलें',onPress:()=>Linking.openURL('tel:112').catch(()=>Alert.alert('112','कृपया फोन से स्वयं 112 डायल करें।'))}])}/>
                <Button title="Resolved" color={GREEN} onPress={() => runBusy(async () => { await updateAdminSosIncident(item.incident_id,'resolved',form[`sos_note_${item.incident_id}`] || ''); setRoleItems(await getAdminSosIncidents(100) || []); })} />
                <Button title="False Alarm" color="#777" onPress={() => runBusy(async () => { await updateAdminSosIncident(item.incident_id,'false_alarm',form[`sos_note_${item.incident_id}`] || ''); setRoleItems(await getAdminSosIncidents(100) || []); })} />
              </> : null}
            </View>
          </> : null}
          {item.acknowledged_at ? <Text style={styles.cardSub}>Acknowledged: {new Date(item.acknowledged_at).toLocaleString()}</Text> : null}
          {item.resolved_at ? <Text style={styles.cardSub}>Closed: {new Date(item.resolved_at).toLocaleString()}</Text> : null}
        </View>)}
        {!roleItems?.length ? <Text style={styles.empty}>अभी कोई SOS incident record उपलब्ध नहीं है।</Text> : null}
      </>;
    }
    if (page === 'partnerRulesList') {
      const partnerLabels = { driver:'Driver', hotel_owner:'Hotel / Homestay Owner', vehicle_owner:'Vehicle Owner' };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Partner Rules Management / पार्टनर नियमावली</Text>
        <Text style={styles.cardSub}>यह Owner-only नियंत्रण है। प्रकाशित और पुराने Version immutable रहेंगे। किसी नियम में बदलाव के लिए नया Version बनाएँ; Publish करने पर पिछला active Version inactive होगा और पुराने declarations सुरक्षित रहेंगे।</Text>
        <Button title="＋ नया नियम संस्करण बनाएँ" color={ORANGE} onPress={() => { setForm({ partner_rule_type:'driver', partner_rule_version:'', partner_rule_title_hi:'', partner_rule_body_hi:'', partner_rule_title_en:'', partner_rule_body_en:'' }); go('partnerRulesEditor'); }} />
        {['driver','hotel_owner','vehicle_owner'].map(type => {
          const rows = (roleItems || []).filter(row => row.partner_type === type);
          return <View key={type} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{partnerLabels[type]}</Text>
            {rows.map(row => <View key={row.version} style={{ paddingVertical:9, borderBottomWidth:1, borderBottomColor:'#E4EBF1' }}>
              <Text style={styles.cardTitle}>Version: {row.version} · {row.active ? 'ACTIVE' : 'Archived / Draft'}</Text>
              <Text style={styles.cardSub}>Hindi: {row.title_hi || '—'} · English: {row.title_en || '—'}</Text>
              <Text style={styles.cardSub}>Created: {row.created_at ? new Date(row.created_at).toLocaleString() : '—'}</Text>
              <Button title="इससे नया Version बनाएँ" color="#4267A5" onPress={() => { setForm({ partner_rule_type:row.partner_type, partner_rule_version:'', partner_rule_title_hi:row.title_hi || '', partner_rule_body_hi:row.body_hi || '', partner_rule_title_en:row.title_en || '', partner_rule_body_en:row.body_en || '' }); go('partnerRulesEditor'); }} />
            </View>)}
            {!rows.length ? <Text style={styles.empty}>इस Partner प्रकार के लिए कोई नियम रिकॉर्ड नहीं मिला।</Text> : null}
          </View>;
        })}
        <Button title="Refresh Rules" onPress={() => loadAdminSection('rules')} />
      </>;
    }
    if (page === 'partnerRulesEditor') {
      const field = (key, title, multiline = false) => <View style={styles.fieldWrap}>
        <Text style={styles.fieldLabel}>{getFormGuidance(key,lang,page,role)?.label || title}</Text>
        <TextInput accessibilityLabel={getFormGuidance(key,lang,page,role)?.label || title} placeholder={formHint(key,lang,page,role)} style={[styles.input, multiline ? { minHeight:150, textAlignVertical:'top' } : null]}
          value={String(form[key] || '')} onChangeText={value => update(key,value)}
          multiline={multiline} maxLength={multiline ? 20000 : 160} />
      </View>;
      const saveRule = (active) => runBusy(async () => {
        await saveAdminPartnerRuleDocument({
          partnerType:form.partner_rule_type,
          version:form.partner_rule_version,
          titleHi:form.partner_rule_title_hi,
          bodyHi:form.partner_rule_body_hi,
          titleEn:form.partner_rule_title_en,
          bodyEn:form.partner_rule_body_en,
          active
        });
        setRoleItems(await getAdminPartnerRuleDocuments() || []);
        Alert.alert(active ? 'नियम प्रकाशित' : 'Draft सुरक्षित', active ? 'नया नियम संस्करण सक्रिय हो गया है। पुराने version सुरक्षित हैं।' : 'नियम Draft के रूप में सुरक्षित हो गया है।');
        go('partnerRulesList');
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>नियम संस्करण Edit / Create</Text>
        <Text style={styles.cardSub}>प्रकाशित करने से पहले Hindi और English दोनों text जाँचें। पुराने स्वीकृति रिकॉर्ड और उनके document snapshots नहीं बदलेंगे।</Text>
        <Text style={styles.fieldLabel}>Partner Type</Text>
        <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8, marginVertical:10 }}>
          {['driver','hotel_owner','vehicle_owner'].map(type => <Button key={type} title={type === 'driver' ? 'Driver' : type === 'hotel_owner' ? 'Hotel Owner' : 'Vehicle Owner'} color={form.partner_rule_type === type ? GREEN : '#4267A5'} onPress={() => update('partner_rule_type',type)} />)}
        </View>
        {field('partner_rule_version','Version ID')}
        {field('partner_rule_title_hi','Hindi Title')}
        {field('partner_rule_body_hi','पूरा नियम – हिंदी',true)}
        {field('partner_rule_title_en','English Title')}
        {field('partner_rule_body_en','Full Rules – English',true)}
        <Button title="Save as Draft" color="#4267A5" onPress={() => saveRule(false)} />
        <Button title="Publish / Activate this Version" color={ORANGE} onPress={() => Alert.alert('नियम प्रकाशित करें?', 'इस Partner प्रकार का वर्तमान Active version बंद होकर नया version सक्रिय होगा।', [{ text:'रद्द करें', style:'cancel' }, { text:'Publish', onPress:() => saveRule(true) }])} />
        <Button title="Cancel" color="#777" onPress={() => go('partnerRulesList')} />
      </>;
    }
    if (page === 'otpVerificationReport') {
      const requests = adminOtpReport?.requests || {};
      const events = adminOtpReport?.events || {};
      const recent = Array.isArray(events.recent) ? events.recent : [];
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>OTP / Call Verification Report</Text>
        <Text style={styles.cardSub}>सुरक्षा के लिए OTP और पूरा मोबाइल नंबर यहाँ नहीं दिखाया जाता। Failed Attempts में गलत OTP, provider failure और rate limit शामिल हैं।</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Verification Requests</Text>
          <Text style={styles.cardSub}>Total: {requests.total ?? 0} · Pending: {requests.pending ?? 0}</Text>
          <Text style={styles.cardSub}>Verified: {requests.verified ?? 0} · Expired: {requests.expired ?? 0}</Text>
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Verification Events</Text>
          <Text style={styles.cardSub}>Total events: {events.total ?? 0}</Text>
          <Text style={styles.cardSub}>Failed: {events.failed ?? 0} · Successful: {events.verified ?? 0} · Expired: {events.expired ?? 0}</Text>
          <Text style={styles.cardSub}>Wrong OTP: {events.wrong_otp ?? 0}</Text>
          <Text style={styles.cardSub}>NaCaller API Failures: {events.provider_failures ?? 0} · HTTP 402: {events.http_402 ?? 0}</Text>
          <Text style={styles.cardSub}>Missed Call events: {events.missed_call ?? 0} · Voice OTP events: {events.voice ?? 0}</Text>
          <Text style={styles.cardSub}>Method-wise records: {JSON.stringify(events.by_method || {})}</Text>
        </View>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Recent Attempts</Text>
        {recent.map((row, index) => <View key={row.created_at + '-' + index} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{String(row.event_type || 'event').replace(/_/g, ' ').toUpperCase()}</Text>
          <Text style={styles.cardSub}>Method: {row.method || 'unknown'} · Provider status: {row.provider_status ?? '—'}</Text>
          <Text style={styles.cardSub}>Time: {row.created_at ? new Date(row.created_at).toLocaleString() : '—'}</Text>
        </View>)}
        {!recent.length ? <Text style={styles.empty}>अभी कोई OTP audit event दर्ज नहीं हुआ है। नई verification activity के बाद यहाँ रिकॉर्ड दिखेगा।</Text> : null}
        <Button title="Refresh OTP Report" onPress={() => loadAdminSection('otpVerificationReport')} />
      </>;
    }
    if (page === 'auditLogsList') {
      const auditRows = Array.isArray(roleItems) ? roleItems : [];
      const normalizedAuditSearch = adminAuditSearch.trim().toLocaleLowerCase();
      const auditNow = Date.now();
      const auditPeriodMs = adminAuditPeriod === '24h' ? 86400000 : adminAuditPeriod === '7d' ? 7 * 86400000 : adminAuditPeriod === '30d' ? 30 * 86400000 : null;
      const filteredAuditRows = auditRows.filter(row => {
        const action = String(row.action || '').toLocaleLowerCase();
        const searchable = [row.action,row.actor_name,row.actor_id,row.target_type,row.target_id,JSON.stringify(row.metadata || {})].join(' ').toLocaleLowerCase();
        if (normalizedAuditSearch && !searchable.includes(normalizedAuditSearch)) return false;
        if (adminAuditCategory !== 'all') {
          const categoryTerms = {
            access:['login','logout','access','permission','operator','admin'],
            payment:['payment','subscription','payout','refund','penalty','finance'],
            driver:['driver','vehicle','document','fare_class'],
            booking:['booking','parcel','hotel','tour','complaint','sos'],
            settings:['setting','service','fare','area','ad','package','rule']
          }[adminAuditCategory] || [];
          if (!categoryTerms.some(term => action.includes(term))) return false;
        }
        if (auditPeriodMs) {
          const createdAt = new Date(row.created_at || 0).getTime();
          if (!Number.isFinite(createdAt) || createdAt < auditNow - auditPeriodMs) return false;
        }
        return true;
      });
      const auditChip = (label, value, selected, setter) => <TouchableOpacity key={value} accessibilityRole="button" onPress={() => setter(value)} style={{ paddingHorizontal:11, paddingVertical:8, borderRadius:18, borderWidth:1, borderColor:selected===value?ADMIN_DEEP:'#CBDCE8', backgroundColor:selected===value?'#EAF5FB':'#FFFFFF', marginRight:6, marginBottom:7 }}>
        <Text style={{ fontSize:12, fontWeight:'800', color:selected===value?ADMIN_DEEP:'#5D7180' }}>{selected===value?'✓ ':''}{label}</Text>
      </TouchableOpacity>;
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:18, padding:16, marginBottom:12, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE, elevation:3 }}>
          <Text style={{ color:'#FFFFFF', fontSize:21, fontWeight:'900' }}>🔐 Admin Audit Logs</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:5, lineHeight:18 }}>प्रशासनिक गतिविधियों का सुरक्षित रिकॉर्ड · केवल Admin Owner</Text>
          <View style={{ flexDirection:'row', gap:8, marginTop:12 }}>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}>
              <Text style={{ color:'#526B7D', fontSize:11, fontWeight:'700' }}>कुल लोड रिकॉर्ड</Text>
              <Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{auditRows.length}</Text>
            </View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}>
              <Text style={{ color:'#526B7D', fontSize:11, fontWeight:'700' }}>फ़िल्टर के बाद</Text>
              <Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{filteredAuditRows.length}</Text>
            </View>
          </View>
        </View>
        <View style={{ backgroundColor:'#FFFFFF', borderRadius:16, borderWidth:1, borderColor:'#DCE7EF', padding:13, marginBottom:12 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900', marginBottom:8 }}>रिकॉर्ड खोजें</Text>
          <TextInput testID="dsafar-admin-audit-search" value={adminAuditSearch} onChangeText={setAdminAuditSearch} placeholder={lang==='hi'?"कार्रवाई, व्यक्ति, ID या विवरण खोजें":"Search action, person, ID or details"} placeholderTextColor={FORM_HINT_COLOR} autoCapitalize="none" style={{ backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#CBDCE8', borderRadius:10, paddingHorizontal:12, paddingVertical:11, color:'#102B43', fontSize:14 }} />
          <Text style={{ color:ADMIN_DEEP, fontWeight:'800', fontSize:12, marginTop:13, marginBottom:7 }}>गतिविधि का प्रकार</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap' }}>
            {auditChip('सभी','all',adminAuditCategory,setAdminAuditCategory)}
            {auditChip('Access','access',adminAuditCategory,setAdminAuditCategory)}
            {auditChip('Payment','payment',adminAuditCategory,setAdminAuditCategory)}
            {auditChip('Driver','driver',adminAuditCategory,setAdminAuditCategory)}
            {auditChip('Booking','booking',adminAuditCategory,setAdminAuditCategory)}
            {auditChip('Settings','settings',adminAuditCategory,setAdminAuditCategory)}
          </View>
          <Text style={{ color:ADMIN_DEEP, fontWeight:'800', fontSize:12, marginTop:5, marginBottom:7 }}>समय सीमा</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap' }}>
            {auditChip('सभी समय','all',adminAuditPeriod,setAdminAuditPeriod)}
            {auditChip('24 घंटे','24h',adminAuditPeriod,setAdminAuditPeriod)}
            {auditChip('7 दिन','7d',adminAuditPeriod,setAdminAuditPeriod)}
            {auditChip('30 दिन','30d',adminAuditPeriod,setAdminAuditPeriod)}
          </View>
          <View style={{ flexDirection:'row', gap:8, marginTop:5 }}>
            <TouchableOpacity accessibilityRole="button" onPress={() => { setAdminAuditSearch(''); setAdminAuditCategory('all'); setAdminAuditPeriod('all'); }} style={{ flex:1, backgroundColor:'#EAF5FB', borderRadius:10, paddingVertical:11, alignItems:'center' }}>
              <Text style={{ color:ADMIN_DEEP, fontWeight:'900', fontSize:12 }}>फ़िल्टर हटाएँ</Text>
            </TouchableOpacity>
            <TouchableOpacity accessibilityRole="button" onPress={() => loadAdminSection('auditLogs')} style={{ flex:1, backgroundColor:ADMIN_DEEP, borderRadius:10, paddingVertical:11, alignItems:'center' }}>
              <Text style={{ color:'#FFFFFF', fontWeight:'900', fontSize:12 }}>↻ Refresh Logs</Text>
            </TouchableOpacity>
          </View>
        </View>
        <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900', marginBottom:9 }}>गतिविधि रिकॉर्ड ({filteredAuditRows.length})</Text>
        {filteredAuditRows.map((row, index) => <View key={row.log_id || `${row.created_at}-${row.action}-${index}`} style={{ backgroundColor:'#FFFFFF', borderRadius:14, padding:14, marginBottom:10, borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900' }}>{String(row.action || 'activity').replace(/_/g, ' ')}</Text>
          <Text style={styles.cardSub}>किसने किया: {row.actor_name || 'Unknown'} · {row.actor_id || '—'}</Text>
          <Text style={styles.cardSub}>किस पर: {row.target_type || '—'} · {row.target_id || '—'}</Text>
          <Text style={styles.cardSub}>समय: {row.created_at ? new Date(row.created_at).toLocaleString() : '—'}</Text>
          <Text style={{ color:'#526357', fontSize:12, marginTop:7, lineHeight:18 }}>विवरण: {JSON.stringify(row.metadata || {})}</Text>
        </View>)}
        {!auditRows.length ? <Text style={styles.empty}>अभी Audit Log उपलब्ध नहीं है या कोई गतिविधि दर्ज नहीं हुई है।</Text> : null}
        {!!auditRows.length && !filteredAuditRows.length ? <Text style={styles.empty}>इन Filters के अनुसार कोई रिकॉर्ड नहीं मिला। फ़िल्टर हटाकर दोबारा देखें।</Text> : null}
        <Text style={{ color:'#6B756B', fontSize:11, lineHeight:17, marginTop:4 }}>नोट: यह स्क्रीन सर्वर से मिले नवीनतम 200 रिकॉर्ड में खोज करती है। पुराने रिकॉर्ड के लिए आगे Pagination/Date-wise Server Query की आवश्यकता होगी।</Text>
      </>;
    }

    if (page === 'adminUsersList') {
'reports'
      return <>
        <View style={{ backgroundColor:'#F3F9FD', borderRadius:20, borderWidth:1, borderColor:'#D8E8F3', padding:15, marginBottom:16 }}>
          <View style={{ flexDirection:'row', alignItems:'center', marginBottom:10 }}>
            <View style={{ width:42, height:42, borderRadius:13, backgroundColor:'#DDF1FC', alignItems:'center', justifyContent:'center', marginRight:11 }}>
              <Text style={{ fontSize:22 }}>🛡️</Text>
            </View>
            <View style={{ flex:1 }}>
              <Text style={{ color:ADMIN_DEEP, fontSize:17, fontWeight:'900' }}>Owner द्वारा Operator account जोड़ें</Text>
              <Text style={{ color:'#6B8293', fontSize:11, marginTop:2 }}>DEV BHOOMI SAFAR · ADMIN ACCESS</Text>
            </View>
          </View>
          <Text style={[styles.cardSub,{lineHeight:19,marginBottom:9}]}>पहले उस व्यक्ति का मोबाइल OTP से account बनना चाहिए। फिर उसका Supabase Auth User ID यहाँ डालें।</Text>
          {renderField('operator_user_id')}
        </View>
        <View style={{ backgroundColor:'#FFFFFF', borderRadius:20, borderWidth:1, borderColor:'#DCE7EF', padding:15, marginBottom:16 }}>
          <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between', marginBottom:12 }}>
            <Text style={[styles.sectionTitle,{marginTop:0,marginBottom:0}]}>Operator permissions</Text>
            <View style={{ backgroundColor:'#FFF1E5', borderRadius:10, paddingHorizontal:9, paddingVertical:5 }}>
              <Text style={{ color:'#B85C16', fontSize:11, fontWeight:'800' }}>{operatorPermissions.length} SELECTED</Text>
            </View>
          </View>
          <View style={{ flexDirection:'row', flexWrap:'wrap', justifyContent:'space-between' }}>
            {ADMIN_OPERATOR_PERMISSION_OPTIONS.map(option => {
              const selected = operatorPermissions.includes(option.key);
              return <TouchableOpacity key={option.key} accessibilityRole="checkbox" accessibilityState={{ checked:selected }} activeOpacity={0.82} style={{ width:'48.5%', minHeight:88, borderRadius:13, paddingHorizontal:10, paddingVertical:10, marginBottom:9, borderWidth:1, borderColor:selected?ADMIN_SKY:'#DCE7EF', backgroundColor:selected?'#EAF6FD':'#FFFFFF', flexDirection:'row', alignItems:'flex-start' }} onPress={() => setOperatorPermissions(old => old.includes(option.key) ? old.filter(x => x !== option.key) : [...old, option.key])}>
                <View style={{ width:22, height:22, borderRadius:7, borderWidth:1.5, borderColor:selected?ADMIN_SKY:'#AABBC8', backgroundColor:selected?ADMIN_SKY:'#FFFFFF', alignItems:'center', justifyContent:'center', marginRight:7, marginTop:1 }}>
                  {selected ? <Text style={{ color:'#FFFFFF', fontSize:14, fontWeight:'900' }}>✓</Text> : null}
                </View>
                <View style={{ flex:1 }}>
                  <Text style={{ color:ADMIN_DEEP, fontSize:11, fontWeight:'900', lineHeight:15 }}>{option.label}</Text>
                  <Text style={{ color:'#526B7D', fontSize:10, fontWeight:'700', marginTop:2 }}>{option.hindi}</Text>
                  <Text style={{ color:'#718596', fontSize:9, lineHeight:13, marginTop:4 }}>{option.description}</Text>
                </View>
              </TouchableOpacity>;
            })}
          </View>
          <Button title="Operator सेव करें" onPress={() => runBusy(async () => { await saveAdminOperator({ userId: form.operator_user_id, permissions: operatorPermissions, active: true }); const rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); setForm({}); Alert.alert('सफल', 'Operator account सेव हो गया।'); })} />
        </View>
        <View style={{ backgroundColor:'#F8FBFD', borderRadius:20, borderWidth:1, borderColor:'#DCE7EF', padding:15, marginBottom:12 }}>
          <Text style={[styles.sectionTitle,{marginTop:0}]}>मौजूदा Admin / Operator</Text>
          {operatorAccounts.map(a => <View key={a.user_id} style={{ backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderRadius:15, padding:13, marginBottom:10 }}>
            <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between', marginBottom:7 }}>
              <Text style={[styles.cardTitle,{flex:1,fontSize:14}]}>{a.admin_level} · {a.user_id}</Text>
              <View style={{ backgroundColor:a.active?'#E7F6ED':'#FCECEC', borderRadius:9, paddingHorizontal:9, paddingVertical:5 }}>
                <Text style={{ color:a.active?'#247747':'#B3261E', fontSize:10, fontWeight:'900' }}>{a.active ? 'Active' : 'Inactive'}</Text>
              </View>
            </View>
            <Text style={[styles.cardSub,{lineHeight:18}]}>स्थिति: {a.active ? 'Active' : 'Inactive'} · अधिकार: {(a.permission_set || []).join(', ') || 'कोई नहीं'}</Text>
            {String(a.admin_level).toLowerCase() === 'operator' ? <Button title={a.active ? 'Deactivate Operator' : 'Activate Operator'} color={a.active ? '#B3261E' : GREEN} onPress={() => runBusy(async () => { await setAdminOperatorActive(a.user_id, !a.active); const rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); })} /> : null}
          </View>)}
          <Text style={[styles.cardSub,{lineHeight:18}]}>Operator permissions server-side database functions से जाँची जाती हैं। Owner सभी अधिकार रखता है; Operator केवल चुनी हुई permissions इस्तेमाल कर सकता है।</Text>
        </View>
      </>;
    }
    if (page === 'serviceAreasList') {
      const activeAreas = serviceAreaRows.filter(area => area.active);
      const classifiedAreas = activeAreas.filter(area => ['hilly','plain'].includes(area.area_type));
      const unclassifiedAreas = activeAreas.length - classifiedAreas.length;
      const hillyAreas = activeAreas.filter(area => area.area_type === 'hilly');
      const hillTimeConfigured = hillyAreas.filter(area => area.morning_start_time && area.night_close_time);
      const hillTimePending = hillyAreas.length - hillTimeConfigured.length;
      const twoWheelerLimitConfigured = activeAreas.filter(area => Number(area.two_wheeler_max_distance_km) > 0);
      const twoWheelerLimitPending = activeAreas.length - twoWheelerLimitConfigured.length;
      const normalizedAreaSearch = serviceAreaSearch.trim().toLocaleLowerCase('hi');
      const visibleServiceAreas = serviceAreaRows.filter(area => {
        const isPending = area.active && !['hilly','plain'].includes(String(area.area_type || '').toLowerCase());
        if (pendingTerrainOnly && !isPending) return false;
        if (!normalizedAreaSearch) return true;
        return `${area.district || ''} ${area.locality || ''}`.toLocaleLowerCase('hi').includes(normalizedAreaSearch);
      });
      const districtGroups = [...new Set(visibleServiceAreas.map(area => area.district || 'अन्य'))]
        .sort((a, b) => a.localeCompare(b, 'hi'))
        .map(district => ({
          district,
          rows: visibleServiceAreas.filter(area => (area.district || 'अन्य') === district),
        }));
      const readiness = taxiSetupReadiness || {};
      const readinessAreas = readiness.service_areas || {};
      const readinessFares = readiness.fare_rules || {};
      const readinessDrivers = readiness.drivers || {};
      const readinessVehicles = readiness.vehicles || {};
      const readinessBookings = readiness.bookings || {};
      const readinessFareCategories = ['sadharan_non_ac','sadharan_ac','deluxe_non_ac','deluxe_ac','luxury_non_ac','super_luxury_non_ac'];
      const readinessActiveFareRules = taxiSetupFareRules.filter(rule => rule.active);
      const readinessCoveredFareSlots = ['hilly','plain'].reduce((count, terrain) => count + readinessFareCategories.filter(category => readinessActiveFareRules.some(rule => String(rule.area_type || '').toLowerCase() === terrain && String(rule.vehicle_category || '').trim().toLowerCase() === category)).length, 0);
      const readinessTerrainPending = Number(readinessAreas.terrain_pending ?? unclassifiedAreas);
      const readinessFarePending = 10 - readinessCoveredFareSlots;
      const readinessApprovedDrivers = Number(readinessDrivers.approved ?? 0);
      const readinessApprovedVehicles = Number(readinessVehicles.approved_active ?? 0);
      const readinessChecks = [
        { label: 'Active Service Areas का Terrain', done: readinessTerrainPending === 0, detail: readinessTerrainPending === 0 ? 'सभी Active क्षेत्रों का Terrain सेट है' : `${readinessTerrainPending} Active क्षेत्र अभी Pending हैं` },
        { label: 'Hill Driving Time', done: hillTimePending === 0, detail: `${hillTimeConfigured.length}/${hillyAreas.length} पहाड़ी क्षेत्रों का समय सेट · ${hillTimePending} बाकी` },
        { label: 'Scooter/Bike Local Distance', done: twoWheelerLimitPending === 0, detail: `${twoWheelerLimitConfigured.length}/${activeAreas.length} Active क्षेत्रों की सीमा सेट · ${twoWheelerLimitPending} बाकी` },
        { label: 'Fare Coverage', done: readinessFarePending === 0, detail: `${readinessCoveredFareSlots}/10 Hilly/Plain + Vehicle Category संयोजन Active हैं · ${readinessFarePending} बाकी` },
        { label: 'Approved Drivers', done: readinessApprovedDrivers > 0, detail: `${readinessApprovedDrivers} Approved Driver` },
        { label: 'Approved & Active Vehicles', done: readinessApprovedVehicles > 0, detail: `${readinessApprovedVehicles} Approved & Active Vehicle` },
      ];
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:20, padding:16, marginBottom:14, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE }}>
          <Text style={{ color:'#FFFFFF', fontSize:19, fontWeight:'900' }}>📍 जिला और स्थानीय क्षेत्र</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>Service Area Management · Taxi Setup</Text>
          <Text style={{ color:'#FFFFFF', fontSize:12, lineHeight:19, marginTop:9 }}>जिलों और Locality के सेवा क्षेत्र, Terrain, Hill Driving Time तथा स्थानीय वाहन सीमाओं का प्रबंधन।</Text>
          <View style={{ flexDirection:'row', gap:8, marginTop:12 }}>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#587184', fontSize:10, fontWeight:'700' }}>Active Areas</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{activeAreas.length}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#247747', fontSize:10, fontWeight:'700' }}>Terrain Set</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{classifiedAreas.length}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:10 }}><Text style={{ color:'#B3261E', fontSize:10, fontWeight:'700' }}>Pending</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{unclassifiedAreas}</Text></View>
          </View>
        </View>
        <View style={{ backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderRadius:18, padding:15, marginBottom:14 }}>
          <Text style={[styles.cardTitle,{fontSize:16,marginBottom:8}]}>Taxi Setup Readiness / टैक्सी तैयारी</Text>
          <Text style={styles.cardSub}>Active Service Areas: {readinessAreas.active ?? activeAreas.length}</Text>
          <Text style={styles.cardSub}>Terrain configured: {readinessAreas.terrain_configured ?? classifiedAreas.length}</Text>
          <Text style={styles.cardSub}>Terrain pending: {readinessAreas.terrain_pending ?? unclassifiedAreas}</Text>
          <Text style={[styles.cardSub, { color: hillTimePending > 0 ? '#B3261E' : SUCCESS, fontWeight: '700' }]}>Hill Driving Time: {hillTimeConfigured.length}/{hillyAreas.length} सेट · {hillTimePending} बाकी</Text>
          <Text style={[styles.cardSub, { color: twoWheelerLimitPending > 0 ? '#B3261E' : SUCCESS, fontWeight: '700' }]}>Scooter/Bike Local Distance: {twoWheelerLimitConfigured.length}/{activeAreas.length} सेट · {twoWheelerLimitPending} बाकी</Text>
          <Text style={styles.cardSub}>Active Fare Rules: {readinessFares.active ?? activeFareRuleCount ?? '—'} (Hilly: {readinessFares.hilly_active ?? '—'} · Plain: {readinessFares.plain_active ?? '—'})</Text>
          <Text style={styles.cardSub}>Drivers: {readinessDrivers.total ?? '—'} · Approved: {readinessDrivers.approved ?? '—'} · Online: {readinessDrivers.approved_online ?? '—'}</Text>
          <Text style={styles.cardSub}>Approved Drivers without Service Area: {readinessDrivers.approved_without_area ?? '—'}</Text>
          <Text style={styles.cardSub}>Vehicles: {readinessVehicles.total ?? '—'} · Approved & Active: {readinessVehicles.approved_active ?? '—'}</Text>
          <Text style={styles.cardSub}>Taxi Bookings: {readinessBookings.total ?? '—'} · Pending: {readinessBookings.pending ?? '—'} · Active Rides: {readinessBookings.active ?? '—'}</Text>
          <Text style={styles.cardSub}>{(readinessAreas.terrain_pending ?? unclassifiedAreas) > 0 ? 'पहले हर Active क्षेत्र में Hilly या Plain चुनें।' : 'सभी Active क्षेत्रों का Terrain सेट है।'}{readinessFarePending > 0 ? ' फिर Fare Management में बाकी Active किराया नियम जोड़ें।' : ''}</Text>
          <View style={{ backgroundColor:'#F1F8FC', borderRadius:12, padding:11, marginTop:10, marginBottom:5 }}><Text style={{ color:ADMIN_DEEP, fontSize:14, fontWeight:'900' }}>✓ Taxi Launch Checklist / सेवा शुरू करने से पहले</Text></View>
          {readinessChecks.map((check, index) => <View key={check.label} style={{ paddingVertical: 6, borderBottomWidth: 0.5, borderBottomColor: '#DDDDDD' }}>
            <Text style={[styles.cardSub, { fontWeight: '700', color: check.done ? SUCCESS : '#B3261E' }]}>{check.done ? '✓' : '•'} {index + 1}. {check.label}</Text>
            <Text style={styles.cardSub}>{check.detail}</Text>
          </View>)}
          <Text style={styles.cardSub}>ध्यान दें: Driver और Vehicle की संख्या शून्य होना केवल Setup Readiness की सूचना है; बिना वास्तविक दस्तावेज़ जाँच और Admin Approval के कोई Driver/Vehicle सक्रिय न करें।</Text>
          <Button title="Fare Coverage देखें / Refresh करें" onPress={() => runBusy(async () => { const rules = await getAdminFareRules(); setTaxiSetupFareRules(rules || []); setActiveFareRuleCount((rules || []).filter(rule => rule.active).length); })} />
          <Button title="Taxi Readiness Refresh करें" onPress={() => runBusy(async () => { const [areas, summary, rules] = await Promise.all([getAdminServiceAreas(), getAdminTaxiSetupReadiness(), getAdminFareRules()]); setServiceAreaRows(areas || []); setTaxiSetupReadiness(summary || null); setTaxiSetupFareRules(rules || []); setActiveFareRuleCount(Number.isFinite(Number(summary?.fare_rules?.active)) ? Number(summary.fare_rules.active) : (rules || []).filter(rule => rule.active).length); })} />
        </View>
        <Text style={[styles.cardSub,{backgroundColor:'#FFF5EC',borderRadius:12,padding:11,lineHeight:18,marginBottom:12}]}>यह Service Area सेटिंग केवल Local Taxi के Auto, Hilly/Plain Terrain और स्थानीय सुरक्षा नियमों के लिए है। Driver के Outstation Pickup और Destination पर इसकी कोई whitelist सीमा लागू नहीं होगी।</Text>
        <View style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={[styles.cardTitle,{fontSize:15}]}>🔎 Service Area खोजें / Pending Terrain Filter</Text>
          <TextInput style={styles.input} value={serviceAreaSearch} onChangeText={setServiceAreaSearch} placeholder={lang==='hi'?"जैसे: उत्तरकाशी या बड़कोट":"E.g. Uttarkashi or Barkot"} placeholderTextColor={FORM_HINT_COLOR} autoCapitalize="none" />
          <Button title={pendingTerrainOnly ? '✓ केवल Pending Terrain दिखाएँ' : 'केवल Pending Terrain दिखाएँ'} color={pendingTerrainOnly ? GREEN : undefined} onPress={() => setPendingTerrainOnly(value => !value)} />
          <Button title="सभी Service Areas दिखाएँ" color={!pendingTerrainOnly && !serviceAreaSearch ? GREEN : '#666666'} onPress={() => { setPendingTerrainOnly(false); setServiceAreaSearch(''); }} />
          <Text style={styles.cardSub}>दिख रहे क्षेत्र: {visibleServiceAreas.length} · कुल Active Pending Terrain: {unclassifiedAreas}</Text>
        </View>
        <View style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={[styles.cardTitle,{fontSize:15}]}>🗺️ एक साथ Terrain सेट करें / Bulk Terrain</Text>
          <Text style={styles.cardSub}>नीचे जिन Active क्षेत्रों को चुना है, केवल उन्हीं पर चुना हुआ Terrain लागू होगा। पहले स्थानीय भूगोल की पुष्टि करें।</Text>
          <Text style={styles.cardSub}>चुने हुए क्षेत्र: {selectedTerrainAreaIds.length}</Text>
          <Text style={styles.cardSub}>Bulk बदलाव से पहले पुष्टि खुलेगी। बिना स्थानीय पुष्टि के Hilly/Plain लागू न करें।</Text>
          <View>
            <Button title="चयनित Hilly करें" onPress={() => { if (!selectedTerrainAreaIds.length) { Alert.alert('चयन जरूरी', 'पहले Service Areas चुनें।'); return; } Alert.alert('Hilly की पुष्टि करें', `${selectedTerrainAreaIds.length} चुने हुए Active क्षेत्रों को Hilly किया जाएगा। क्या आपने हर क्षेत्र का भूगोल जाँच लिया है?`, [{ text: 'रद्द करें', style: 'cancel' }, { text: 'हाँ, Hilly सेव करें', onPress: () => runBusy(async () => { const n = await bulkSetAdminServiceAreaTerrain(selectedTerrainAreaIds, 'hilly'); setServiceAreaRows(await getAdminServiceAreas() || []); setSelectedTerrainAreaIds([]); Alert.alert('Terrain सेव', `${n} क्षेत्रों को Hilly सेट किया गया।`); }) }]); }} />
            <Button title="चयनित Plain करें" onPress={() => { if (!selectedTerrainAreaIds.length) { Alert.alert('चयन जरूरी', 'पहले Service Areas चुनें।'); return; } Alert.alert('Plain की पुष्टि करें', `${selectedTerrainAreaIds.length} चुने हुए Active क्षेत्रों को Plain किया जाएगा। क्या आपने हर क्षेत्र का भूगोल जाँच लिया है?`, [{ text: 'रद्द करें', style: 'cancel' }, { text: 'हाँ, Plain सेव करें', onPress: () => runBusy(async () => { const n = await bulkSetAdminServiceAreaTerrain(selectedTerrainAreaIds, 'plain'); setServiceAreaRows(await getAdminServiceAreas() || []); setSelectedTerrainAreaIds([]); Alert.alert('Terrain सेव', `${n} क्षेत्रों को Plain सेट किया गया।`); }) }]); }} />
          </View>
          <Button title="चयन साफ करें" color="#666666" onPress={() => setSelectedTerrainAreaIds([])} />
        </View>
        {renderField('district')}{renderField('locality')}
        <TouchableOpacity style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setForm(old => ({ ...old, area_type: old.area_type === 'hilly' ? 'plain' : 'hilly' }))}><Text style={styles.cardTitle}>Terrain: {form.area_type === 'hilly' ? 'Hilly / पहाड़ी' : form.area_type === 'plain' ? 'Plain / मैदानी' : 'अभी चुनें'}</Text></TouchableOpacity>
        <TouchableOpacity style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setForm(old => ({ ...old, local_auto_enabled: old.local_auto_enabled === 'true' ? 'false' : 'true' }))}><Text style={styles.cardTitle}>Auto सेवा: {form.local_auto_enabled === 'true' ? 'चालू' : 'बंद'}</Text></TouchableOpacity>
        <TouchableOpacity style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setForm(old => ({ ...old, area_active: old.area_active === 'false' ? 'true' : 'false' }))}><Text style={styles.cardTitle}>क्षेत्र स्थिति: {form.area_active === 'false' ? 'Inactive' : 'Active'}</Text></TouchableOpacity>
        <Button title="सेवा क्षेत्र सेव करें" onPress={() => runBusy(async () => { if (!String(form.district || '').trim() || !String(form.locality || '').trim()) throw new Error('जिला और locality दोनों भरें।'); await saveAdminServiceArea({ id: form.area_id || null, district:form.district.trim(), locality:form.locality.trim(), localAutoEnabled:form.local_auto_enabled !== 'false', active:form.area_active !== 'false', areaType:form.area_type || null }); setServiceAreaRows(await getAdminServiceAreas() || []); setForm({}); Alert.alert('सफल','Service area सेव हो गया।'); })} />
        {districtGroups.length === 0 ? <Text style={styles.empty}>इस खोज या Filter में कोई Service Area नहीं मिला।</Text> : null}
        {districtGroups.map(group => {
          const activeInDistrict = group.rows.filter(area => area.active);
          const hillyInDistrict = activeInDistrict.filter(area => area.area_type === 'hilly').length;
          const plainInDistrict = activeInDistrict.filter(area => area.area_type === 'plain').length;
          const pendingInDistrict = activeInDistrict.length - hillyInDistrict - plainInDistrict;
          const districtIds = activeInDistrict.map(area => area.id);
          const allDistrictSelected = districtIds.length > 0 && districtIds.every(id => selectedTerrainAreaIds.includes(id));
          return <View key={group.district} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.cardTitle,{fontSize:16,color:ADMIN_DEEP}]}>{group.district} · {activeInDistrict.length} Active क्षेत्र</Text>
            <Text style={styles.cardSub}>Hilly: {hillyInDistrict} · Plain: {plainInDistrict} · पुष्टि बाकी: {pendingInDistrict} · Inactive: {group.rows.length - activeInDistrict.length}</Text>
            {districtIds.length > 0 ? <Button title={allDistrictSelected ? '✓ जिले के सभी Active क्षेत्र चयनित' : 'इस जिले के सभी Active क्षेत्र चुनें'} color={allDistrictSelected ? GREEN : undefined} onPress={() => setSelectedTerrainAreaIds(old => allDistrictSelected ? old.filter(id => !districtIds.includes(id)) : [...new Set([...old, ...districtIds])])} /> : null}
            {group.rows.map(area => <View key={area.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
              <Text style={[styles.cardTitle,{fontSize:15,color:ADMIN_DEEP}]}>{area.locality}</Text>
              <Text style={styles.cardSub}>Terrain: {area.area_type || 'अभी सेट नहीं'} · Auto: {area.local_auto_enabled ? 'चालू' : 'बंद'} · {area.active ? 'Active' : 'Inactive'}</Text>
              {area.active && area.area_type === 'hilly' ? (() => {
                const morningKey = `hill_time_morning_${area.id}`;
                const nightKey = `hill_time_night_${area.id}`;
                const morningValue = form[morningKey] ?? (area.morning_start_time ? String(area.morning_start_time).slice(0,5) : '');
                const nightValue = form[nightKey] ?? (area.night_close_time ? String(area.night_close_time).slice(0,5) : '');
                return <View style={{ marginTop: 8 }}>
                  <Text style={styles.fieldLabel}>सुबह ड्राइविंग शुरू (IST) · HH:MM</Text>
                  <TextInput style={styles.input} value={morningValue} onChangeText={value => setForm(old => ({ ...old, [morningKey]: value }))} placeholder={lang==='hi'?"जैसे: 06:00 (सुबह)":"E.g. 06:00 (morning)"} placeholderTextColor={FORM_HINT_COLOR} autoCapitalize="none" />
                  <Text style={[styles.fieldLabel, { marginTop: 8 }]}>रात ड्राइविंग बंद (IST) · HH:MM</Text>
                  <TextInput style={styles.input} value={nightValue} onChangeText={value => setForm(old => ({ ...old, [nightKey]: value }))} placeholder={lang==='hi'?"जैसे: 19:00 (शाम)":"E.g. 19:00 (evening)"} placeholderTextColor={FORM_HINT_COLOR} autoCapitalize="none" />
                  <Text style={styles.cardSub}>{morningValue && nightValue ? `अनुमत समय: ${morningValue} से ${nightValue}` : 'समय सेट नहीं — इस क्षेत्र में Taxi/Sharing बुकिंग बंद रहेगी।'}</Text>
                  <Button title="Hill Driving Time सेव करें" onPress={() => runBusy(async () => {
                    if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(morningValue) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(nightValue)) throw new Error('सुबह और रात दोनों समय HH:MM format में भरें।');
                    if (morningValue >= nightValue) throw new Error('सुबह का समय रात के समय से पहले होना चाहिए।');
                    await setAdminHillDrivingWindow({ serviceAreaId: area.id, areaType: 'hilly', morningStartTime: morningValue, nightCloseTime: nightValue });
                    const refreshed = await getAdminServiceAreas();
                    setServiceAreaRows(refreshed || []);
                    setForm(old => { const next = { ...old }; delete next[morningKey]; delete next[nightKey]; return next; });
                    Alert.alert('सफल', `${area.locality} का Hill Driving Time सेव हो गया।`);
                  })} />
                </View>;
              })() : null}
              {area.active ? (() => {
                const distanceKey = `two_wheeler_distance_${area.id}`;
                const distanceValue = form[distanceKey] ?? (area.two_wheeler_max_distance_km == null ? '' : String(area.two_wheeler_max_distance_km));
                return <View style={{ marginTop: 8 }}>
                  <Text style={styles.fieldLabel}>Scooter / Bike की अधिकतम Local दूरी (KM)</Text>
                  <TextInput style={styles.input} value={distanceValue} onChangeText={value => setForm(old => ({ ...old, [distanceKey]: value }))} placeholder={lang==='hi'?"अधिकतम दूरी km में, जैसे: 15":"Maximum distance in km, e.g. 15"} placeholderTextColor={FORM_HINT_COLOR} keyboardType="numeric" />
                  <Text style={styles.cardSub}>पहाड़ी क्षेत्रों में आपकी तय सीमा 15–20 KM के बीच रखें। सीमा सेट न होने पर Scooter/Bike booking database द्वारा रोकी जाएगी।</Text>
                  <Button title="Scooter / Bike दूरी सीमा सेव करें" onPress={() => runBusy(async () => {
                    const raw = String(distanceValue || '').trim();
                    const distance = Number(raw);
                    if (!raw || !Number.isFinite(distance) || distance <= 0 || distance > 200) throw new Error('दूरी 1 से 200 KM के बीच सही संख्या में भरें।');
                    if (area.area_type === 'hilly' && (distance < 15 || distance > 20)) throw new Error('पहाड़ी क्षेत्रों में Scooter/Bike की सीमा 15 से 20 KM के बीच रखें।');
                    await setAdminTwoWheelerDistanceLimit(area.id, distance);
                    setServiceAreaRows(await getAdminServiceAreas() || []);
                    setForm(old => { const next = { ...old }; delete next[distanceKey]; return next; });
                    Alert.alert('सफल', `${area.locality} की Scooter/Bike दूरी सीमा ${distance} KM सेव हो गई।`);
                  })} />
                </View>;
              })() : null}
              {area.active ? <Button title={selectedTerrainAreaIds.includes(area.id) ? '✓ Bulk चयनित' : 'Bulk Terrain के लिए चुनें'} color={selectedTerrainAreaIds.includes(area.id) ? GREEN : undefined} onPress={() => setSelectedTerrainAreaIds(old => old.includes(area.id) ? old.filter(id => id !== area.id) : [...old, area.id])} /> : null}
              <Text style={styles.cardSub}>GPS Polygon: {area.boundary_geojson ? 'Configured' : 'अभी सेट नहीं'}</Text>
              <Button title="GPS Polygon GeoJSON सेट / Edit करें" onPress={() => setForm(old => ({ ...old, [`boundary_${area.id}`]: JSON.stringify(area.boundary_geojson || { type: 'Polygon', coordinates: [] }, null, 2) }))} />
              {Object.prototype.hasOwnProperty.call(form, `boundary_${area.id}`) ? <>
                <TextInput style={[styles.input,{minHeight:150,textAlignVertical:'top'}]} multiline numberOfLines={8} autoCapitalize="none" value={String(form[`boundary_${area.id}`] || '')} onChangeText={value => update(`boundary_${area.id}`,value)} placeholder={lang==='hi'?"GeoJSON Polygon: [longitude, latitude] निर्देशांक":"GeoJSON Polygon: [longitude, latitude] coordinates"} />
                <Text style={styles.cardSub}>केवल सत्यापित GeoJSON Polygon डालें। Coordinates क्रम [Longitude, Latitude] होना चाहिए। यह Service Area Management permission वाले Admin के लिए है।</Text>
                <Button title="इस Service Area का Polygon सुरक्षित करें" onPress={() => runBusy(async () => { await saveAdminServiceAreaBoundary(area.id, form[`boundary_${area.id}`]); setServiceAreaRows(await getAdminServiceAreas() || []); setForm(old => { const next={...old}; delete next[`boundary_${area.id}`]; return next; }); Alert.alert('सफल','GPS Polygon सुरक्षित हो गया।'); })} />
              </> : null}
              <Button title="Edit / Terrain सेट करें" onPress={() => setForm({ district: area.district, locality: area.locality, area_type: area.area_type || '', local_auto_enabled: String(area.local_auto_enabled), area_active: String(area.active), area_id: area.id })} />
              <Button title={area.active ? 'क्षेत्र बंद करें' : 'क्षेत्र चालू करें'} color={area.active ? '#B3261E' : GREEN} onPress={() => runBusy(async () => { await setAdminServiceAreaStatus(area.id,!area.active); setServiceAreaRows(await getAdminServiceAreas() || []); })} />
              {form.area_id === area.id ? <Button title="इस क्षेत्र की Terrain सेव करें" onPress={() => runBusy(async () => { if (!form.area_type) throw new Error('Hilly या Plain चुनें।'); await saveAdminServiceArea({ id: area.id, district: area.district, locality: area.locality, localAutoEnabled: area.local_auto_enabled, active: area.active, areaType: form.area_type }); setServiceAreaRows(await getAdminServiceAreas() || []); setForm({}); Alert.alert('सफल','Terrain classification सेव हो गया।'); })} /> : null}
            </View>)}
          </View>;
        })}
        <Text style={styles.cardSub}>Fare estimate के लिए हर active locality में Hilly/Plain चुनना जरूरी है। पहाड़ी क्षेत्रों में सुबह और रात का समय भी अलग-अलग सेट करें; बिना समय के पहाड़ी Taxi और Sharing Trip database स्तर पर रोकी जाएगी।</Text>
      </>;
    }
    if (page === 'adsList') {
      return <><Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'विज्ञापन प्रबंधन' : 'Advertisement Management'}</Text><Text style={styles.cardSub}>{lang === 'hi' ? 'अधिकतम 4 सक्रिय विज्ञापन · प्रत्येक विज्ञापन 20 सेकंड · क्रम से लगातार रोटेशन' : 'Up to 4 active advertisements · 20 seconds each · continuous rotation'}</Text><Button title={lang === 'hi' ? '+ नया विज्ञापन बनाएँ' : '+ Create New Advertisement'} onPress={() => go('ads')} />
        {roleItems.length === 0 ? <Text style={styles.empty}>अभी कोई विज्ञापन रिकॉर्ड नहीं है।</Text> : roleItems.map(ad => <View key={ad.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{ad.title || 'Untitled ad'}</Text>
          <Text style={styles.cardSub}>{lang === 'hi' ? 'विज्ञापनदाता' : 'Advertiser'}: {ad.advertiser_type || '—'} · {lang === 'hi' ? 'स्थान' : 'Placement'}: {({ poster: lang === 'hi' ? 'पोस्टर' : 'Poster', devbhoomi_ticker: lang === 'hi' ? 'पहली नीली पट्टी · अपने ऑफर' : 'First blue ticker · Own offers', partner_ticker: lang === 'hi' ? 'दूसरी नीली पट्टी · पार्टनर विज्ञापन' : 'Second blue ticker · Partner ads' })[String(ad.placement || 'poster').toLowerCase()] || ad.placement || 'Poster'} · {lang === 'hi' ? 'स्थिति' : 'Status'}: {ad.approval_status === 'approved' ? (lang === 'hi' ? 'स्वीकृत' : 'Approved') : ad.approval_status === 'pending' ? (lang === 'hi' ? 'लंबित' : 'Pending') : ad.approval_status === 'rejected' ? (lang === 'hi' ? 'अस्वीकृत' : 'Rejected') : (ad.approval_status || '—')} · {ad.active ? (lang === 'hi' ? 'चालू' : 'Active') : (lang === 'hi' ? 'बंद' : 'Inactive')}</Text>
          <Text style={styles.cardSub}>{ad.message || ''}</Text>
          {adPreviewItems(ad.media||[],ad.image_url).length ? <AdvertisementPreview items={adPreviewItems(ad.media||[],ad.image_url)} caption={ad.message||''} lang={lang} emergencyActive={Boolean(localEmergency.active)} collapsed={adPreviewItems(ad.media||[],ad.image_url).some(item=>item.kind==='video')}/> : null}
          <Text style={styles.cardSub}>{ad.start_at ? new Date(ad.start_at).toLocaleString() : 'तारीख नहीं'} → {ad.end_at ? new Date(ad.end_at).toLocaleString() : 'तारीख नहीं'}</Text>
          {ad.image_path ? <Text style={styles.cardSub}>Image path: {ad.image_path}</Text> : null}
          <Button title="विज्ञापन Edit करें" color="#4267A5" onPress={() => { setForm({ id:ad.id, title:ad.title || '', advertiser_type:(/hotel/i.test(String(ad.advertiser_type||''))?'hotel':/taxi|cab|driver/i.test(String(ad.advertiser_type||''))?'taxi':'platform'), placement:ad.placement || (/hotel|taxi|cab|driver/i.test(String(ad.advertiser_type||''))?'partner_ticker':'devbhoomi_ticker'), image_path:ad.image_path || '', message:ad.message || '', start_at:ad.start_at || '', end_at:ad.end_at || '' }); go('ads'); }} />
          {!ad.active ? <Button title={ad.approval_status === 'approved' ? 'Activate Advertisement' : 'Approve & Activate'} onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'approved', true); const rows = await getAdminAds(); setRoleItems(rows || []); })} /> : <Button title={lang === 'hi' ? 'विज्ञापन रोकें' : 'Pause Advertisement'} color="#B3261E" onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'approved', false); const rows = await getAdminAds(); setRoleItems(rows || []); })} />}
          {ad.approval_status !== 'rejected' ? <Button title={lang === 'hi' ? 'अस्वीकार करें' : 'Reject'} color="#777" onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'rejected'); const rows = await getAdminAds(); setRoleItems(rows || []); })} /> : null}
          <Button title="विज्ञापन Delete करें" color="#B3261E" onPress={() => Alert.alert('विज्ञापन हटाएँ?', `“${ad.title || 'यह विज्ञापन'}” स्थायी रूप से हट जाएगा।`, [{ text:'रद्द करें', style:'cancel' }, { text:'Delete करें', style:'destructive', onPress:() => runBusy(async () => { await deleteAdminAd(ad.id); const rows = await getAdminAds(); setRoleItems(rows || []); setActiveAds(current => current.filter(item => item.id !== ad.id)); setActiveAdIndex(0); Alert.alert('हटा दिया गया','विज्ञापन हट गया है।'); }) }])} />
        </View>)}</>;
    }

    if (page === 'tourPackagesList') {
      const packageQuery = String(form.admin_tour_package_search || '').trim().toLowerCase();
      const packageStatus = form.admin_tour_package_status || 'all';
      const packageActive = form.admin_tour_package_active || 'all';
      const visiblePackages = roleItems.filter(item => {
        const matchesQuery = !packageQuery || [item.title,item.description,item.approval_status,item.id].some(value => String(value || '').toLowerCase().includes(packageQuery));
        const matchesStatus = packageStatus === 'all' || String(item.approval_status || '').toLowerCase() === packageStatus;
        const matchesActive = packageActive === 'all' || (packageActive === 'active' ? !!item.active : !item.active);
        return matchesQuery && matchesStatus && matchesActive;
      });
      const packageCount = status => roleItems.filter(item => String(item.approval_status || '').toLowerCase() === status).length;
      return <>
        {adminMenuAllowed('bookings') ? <>
          <View style={{ backgroundColor:'#E7F4FB', borderRadius:16, padding:14, marginBottom:12, borderLeftWidth:5, borderLeftColor:ADMIN_ORANGE }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:19, fontWeight:'900' }}>चारधाम वाहन दरें · Admin</Text>
            <Text style={{ color:'#426176', fontSize:12, marginTop:4 }}>दरें पूरी गाड़ी के लिए हैं। नई दर केवल नई बुकिंग पर लागू होगी।</Text>
          </View>
          {charDhamRates.map(rate => <View key={rate.dham_option} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{rate.dham_option==='four_dham'?'चारों धाम':rate.dham_option==='two_dham'?'2 धाम':'1 धाम'}</Text>
            <Text style={styles.fieldLabel}>पूरी गाड़ी का किराया (₹)</Text>
            <TextInput placeholder={lang==='hi'?"जैसे: 25000":"E.g. 25000"} style={styles.input} keyboardType="number-pad" defaultValue={String(Number(rate.vehicle_price))} onChangeText={value=>setCharDhamRates(current=>current.map(x=>x.dham_option===rate.dham_option?{...x,_editPrice:value}:x))} />
            <Text style={styles.fieldLabel}>अवधि (दिन)</Text>
            <TextInput placeholder={lang==='hi'?"जैसे: 10":"E.g. 10"} style={styles.input} keyboardType="number-pad" defaultValue={String(rate.duration_days)} onChangeText={value=>setCharDhamRates(current=>current.map(x=>x.dham_option===rate.dham_option?{...x,_editDays:value}:x))} />
            <Button title="दर सेव करें" onPress={()=>runBusy(async()=>{
              const price=Number(rate._editPrice ?? rate.vehicle_price), days=Number(rate._editDays ?? rate.duration_days);
              if(!Number.isFinite(price)||price<1||!Number.isInteger(days)||days<1||days>30) throw new Error('किराया और दिन सही भरें।');
              await adminSetCharDhamRate({dhamOption:rate.dham_option,vehiclePrice:price,durationDays:days,active:rate.active});
              setCharDhamRates(await getCharDhamRates() || []);
              Alert.alert('दर अपडेट','चारधाम की नई वाहन दर सेव हो गई।');
            })} />
          </View>)}
          {charDhamAdminLoadError ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>{charDhamAdminLoadError}</Text> : null}
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>चारधाम बुकिंग अनुरोध ({adminCharDhamBookings.length})</Text>
          {adminCharDhamBookings.map(item=><View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{item.package_title || item.dham_option}</Text>
            <Text style={styles.cardSub}>तारीख: {item.travel_date} · यात्री: {item.passenger_count} · ₹{Number(item.vehicle_price).toLocaleString('en-IN')} पूरी गाड़ी</Text>
            <Text style={styles.cardSub}>स्थिति: {item.booking_status} · Driver: {item.assigned_driver_id || 'अभी assign नहीं'}</Text>
            {!item.assigned_driver_id ? (charDhamEligibleDrivers.length ? charDhamEligibleDrivers.map(driver => driver.vehicles.map(vehicle =>
              <Button key={item.id+'-'+vehicle.id} title={`Assign ${driver.profile?.full_name || 'Driver'} · ${vehicle.registration_number || vehicle.make_model || vehicle.category}`} onPress={()=>Alert.alert('चारधाम ड्राइवर असाइन करें?',`${driver.profile?.full_name || 'Driver'} · ${vehicle.registration_number || vehicle.make_model || vehicle.category}`,[{text:'रद्द',style:'cancel'},{text:'Assign',onPress:()=>runBusy(async()=>{
                await adminAssignCharDhamDriver({bookingId:item.id,driverId:driver.user_id,vehicleId:vehicle.id});
                const [bookingsResult,eligibleResult]=await Promise.allSettled([getAdminCharDhamBookings(),getAdminEligibleCharDhamDrivers()]);
                if(bookingsResult.status==='fulfilled') setAdminCharDhamBookings(bookingsResult.value||[]);
                if(eligibleResult.status==='fulfilled') setCharDhamEligibleDrivers(eligibleResult.value||[]);
                setCharDhamAdminLoadError(bookingsResult.status==='rejected'||eligibleResult.status==='rejected'?'चारधाम असाइनमेंट सेव हुआ, लेकिन कुछ सूची अपडेट नहीं हुई। Refresh करें।':'');
                Alert.alert('असाइन हो गया','ड्राइवर और गाड़ी बुकिंग में जोड़ दिए गए।');
              })}])} />
            )) : <Text style={styles.cardSub}>अभी कोई Approved Driver और Active Approved Vehicle उपलब्ध नहीं है। Approval पूरा होने के बाद यहाँ Assign विकल्प आएगा।</Text>) : null}
          </View>)}
        </> : null}
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:18, padding:15, marginTop:8, marginBottom:12, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE }}>
          <Text style={{ color:'#FFFFFF', fontSize:20, fontWeight:'900' }}>Tour Package Management</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>पैकेज, कीमत, अवधि और Publish Status एक जगह manage करें।</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap', gap:7, marginTop:12 }}>
            {[{label:'TOTAL',value:roleItems.length},{label:'PENDING',value:packageCount('pending')},{label:'APPROVED',value:packageCount('approved')},{label:'REJECTED',value:packageCount('rejected')}].map(stat => <View key={stat.label} style={{ flexGrow:1, flexBasis:'21%', backgroundColor:'#FFFFFF', borderRadius:10, padding:9 }}>
              <Text style={{ color:'#607789', fontSize:9, fontWeight:'900' }}>{stat.label}</Text><Text style={{ color:ADMIN_DEEP, fontSize:19, fontWeight:'900', marginTop:2 }}>{stat.value}</Text>
            </View>)}
          </View>
        </View>
        <View style={{ backgroundColor:'#F5F9FC', borderWidth:1, borderColor:'#DCE7EF', borderRadius:14, padding:12, marginBottom:12 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'900', marginBottom:4 }}>SEARCH & FILTER</Text>
          <TextInput style={styles.input} value={form.admin_tour_package_search || ''} onChangeText={v => update('admin_tour_package_search',v)} placeholder={lang==='hi'?"पैकेज का नाम, विवरण या ID खोजें":"Search package name, description or ID"} />
          <Text style={styles.fieldLabel}>Approval Status</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:6,marginBottom:8}}>
            {['all','pending','approved','rejected'].map(value => <Button key={value} title={(packageStatus===value ? '✓ ' : '')+(value==='all'?'सभी':value)} color={packageStatus===value ? ADMIN_SKY : '#667788'} onPress={() => update('admin_tour_package_status',value)} />)}
          </View>
          <Text style={styles.fieldLabel}>Package Availability</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>
            {['all','active','inactive'].map(value => <Button key={value} title={(packageActive===value ? '✓ ' : '')+(value==='all'?'सभी':value)} color={packageActive===value ? ADMIN_SKY : '#667788'} onPress={() => update('admin_tour_package_active',value)} />)}
          </View>
          <Text style={[styles.cardSub,{marginTop:8}]}>कुल पैकेज: {roleItems.length} · फ़िल्टर के बाद: {visiblePackages.length}</Text>
        </View>
        <Button title="+ नया Tour Package" onPress={() => { setSelectedTourPackagePhoto(null); go('tourPackageForm', { adult_price:'', child_price:'0', duration_days:'1' }); }} />
        {visiblePackages.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <View style={{ flexDirection:'row', justifyContent:'space-between', alignItems:'center', flexWrap:'wrap', gap:8 }}>
            <Text style={styles.cardTitle}>{item.title}</Text>
            <View style={{ backgroundColor:item.approval_status === 'approved' ? '#E8F5EC' : item.approval_status === 'rejected' ? '#FCE8E6' : '#FFF2E5', paddingHorizontal:10, paddingVertical:5, borderRadius:18 }}>
              <Text style={{ color:item.approval_status === 'approved' ? '#24734B' : item.approval_status === 'rejected' ? '#B3261E' : '#99530D', fontSize:10, fontWeight:'900' }}>{String(item.approval_status || 'pending').toUpperCase()}</Text>
            </View>
          </View>
          <Text style={styles.cardSub}>Adult ₹{item.adult_price ?? item.price} · Child ₹{item.child_price ?? '—'} · {item.duration_days || '—'} दिन</Text>
          <Text style={styles.cardSub}>Availability: {item.active ? 'Active' : 'Inactive'} · Package ID: {item.id}</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap', gap:7, marginTop:8 }}>
            <Button title="Edit" onPress={() => { const asText = value => Array.isArray(value) ? value.join('\n') : String(value ?? ''); setSelectedTourPackagePhoto(null); go('tourPackageForm', {...item, itinerary:asText(item.itinerary), inclusions:asText(item.inclusions), exclusions:asText(item.exclusions)}); }} />
            {item.approval_status !== 'approved' ? <Button title="Approve & Publish" onPress={() => runBusy(async () => { await setAdminTourPackageStatus(item.id,'approved',true); setRoleItems(await getAdminTourPackages() || []); })} /> : <Button title="Pause" color="#B3261E" onPress={() => runBusy(async () => { await setAdminTourPackageStatus(item.id,'approved',false); setRoleItems(await getAdminTourPackages() || []); })} />}
            <Button title="Reject" color="#777" onPress={() => runBusy(async () => { await setAdminTourPackageStatus(item.id,'rejected',false); setRoleItems(await getAdminTourPackages() || []); })} />
          </View>
        </View>)}
        {!visiblePackages.length ? <Text style={styles.empty}>{roleItems.length ? 'इन फ़िल्टर से कोई Tour Package नहीं मिला।' : 'अभी कोई Tour Package उपलब्ध नहीं है।'}</Text> : null}
        <Button title="Tour Package सूची Refresh करें" color={ADMIN_SKY} onPress={() => runBusy(async () => setRoleItems(await getAdminTourPackages() || []))} />
      </>;
    }

    if (page === 'tourismDestinationsList') {
      const query = String(form.admin_tourism_search || '').trim().toLowerCase();
      const statusFilter = form.admin_tourism_status || 'all';
      const mandalFilter = form.admin_tourism_mandal || 'all';
      const categoryFilter = form.admin_tourism_category || 'all';
      const visibleDestinations = roleItems.filter(item => {
        const matchesSearch = !query || [item.name,item.slug,item.district,item.locality,item.category,item.terrain,item.description,item.status].some(value => String(value || '').toLowerCase().includes(query));
        return matchesSearch
          && (statusFilter === 'all' || String(item.status || '').toLowerCase() === statusFilter)
          && (mandalFilter === 'all' || item.mandal === mandalFilter)
          && (categoryFilter === 'all' || item.category === categoryFilter);
      });
      const destinationCount = status => roleItems.filter(item => String(item.status || '').toLowerCase() === status).length;
      const filterButton = (label, value, field) => <TouchableOpacity key={value} accessibilityRole="button" onPress={() => update(field,value)} style={{paddingHorizontal:11,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:(form[field] || 'all')===value?ADMIN_SKY:'#CBDCE8',backgroundColor:(form[field] || 'all')===value?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:6}}><Text style={{fontSize:12,fontWeight:'800',color:(form[field] || 'all')===value?ADMIN_DEEP:'#475569'}}>{(form[field] || 'all')===value?'✓ ':''}{label}</Text></TouchableOpacity>;
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:18, padding:15, marginBottom:12, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE }}>
          <Text style={{ color:'#FFFFFF', fontSize:20, fontWeight:'900' }}>Tourism Destinations</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>गढ़वाल और कुमाऊँ के मंदिर, झील, ट्रेक, गाँव और अन्य पर्यटन स्थल। ये रिकॉर्ड Taxi Service Areas से अलग हैं।</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap', gap:7, marginTop:12 }}>
            {[{label:'TOTAL',value:roleItems.length},{label:'DRAFT',value:destinationCount('draft')},{label:'PUBLISHED',value:destinationCount('published')},{label:'SHOWING',value:visibleDestinations.length}].map(stat => <View key={stat.label} style={{ flexGrow:1, flexBasis:'21%', backgroundColor:'#FFFFFF', borderRadius:10, padding:9 }}>
              <Text style={{ color:'#607789', fontSize:9, fontWeight:'900' }}>{stat.label}</Text>
              <Text style={{ color:ADMIN_DEEP, fontSize:19, fontWeight:'900', marginTop:2 }}>{stat.value}</Text>
            </View>)}
          </View>
        </View>
        <View style={{ backgroundColor:'#F5F9FC', borderWidth:1, borderColor:'#DCE7EF', borderRadius:14, padding:12, marginBottom:12 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'900', marginBottom:4 }}>SEARCH & FILTER</Text>
          <TextInput style={styles.input} value={form.admin_tourism_search || ''} onChangeText={v => update('admin_tourism_search',v)} placeholder={lang==='hi'?"स्थल, जिला, Slug या श्रेणी खोजें":"Search destination, district, slug or category"} />
          <Text style={styles.fieldLabel}>Publish Status</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>{[['all','सभी'],['draft','Draft'],['published','Published']].map(([v,l])=>filterButton(l,v,'admin_tourism_status'))}</View>
          <Text style={styles.fieldLabel}>मंडल</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>{[['all','सभी'],['garhwal','गढ़वाल'],['kumaon','कुमाऊँ']].map(([v,l])=>filterButton(l,v,'admin_tourism_mandal'))}</View>
          <Text style={styles.fieldLabel}>पर्यटन श्रेणी</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>{[['all','सभी'],['religious','धार्मिक'],['lake','झील'],['waterfall','झरना'],['trek','ट्रेक'],['glacier','ग्लेशियर'],['valley','घाटी'],['wildlife','वन्यजीव'],['heritage','ऐतिहासिक'],['village','गाँव'],['viewpoint','दृश्य स्थल'],['adventure','एडवेंचर'],['other','अन्य']].map(([v,l])=>filterButton(l,v,'admin_tourism_category'))}</View>
          <Text style={[styles.cardSub,{marginTop:7}]}>कुल रिकॉर्ड: {roleItems.length} · फ़िल्टर परिणाम: {visibleDestinations.length}</Text>
        </View>
        <Button title="+ नया पर्यटन स्थल जोड़ें" onPress={() => { setForm({ mandal:'garhwal', category:'religious', terrain:'hilly', status:'draft' }); go('tourismDestinationForm'); }} />
        <View style={[styles.record,{borderColor:'#D7B56D',borderWidth:1,borderLeftWidth:5,borderLeftColor:ADMIN_ORANGE,borderRadius:15}]}>
          <Text style={styles.cardTitle}>13 जिलों का Tourism Bulk Import / थोक आयात</Text>
          <Text style={styles.cardSub}>61 तैयार रिकॉर्ड केवल Draft में जोड़े जाएँगे। पहले से मौजूद (जिला + Slug) रिकॉर्ड नहीं बदलेंगे। Publish अपने आप नहीं होगा। यह कार्रवाई Admin की tourism_management RLS अनुमति से ही चलेगी।</Text>
          <Button title={busy ? 'Import चल रहा है…' : '61 Draft पर्यटन स्थल Import करें'} onPress={() => Alert.alert('Draft Import की पुष्टि', '61 रिकॉर्ड Supabase में जोड़ने का प्रयास होगा। मौजूदा रिकॉर्ड नहीं बदलेंगे और कोई स्थल प्रकाशित नहीं होगा। जारी रखें?', [{text:'रद्द करें',style:'cancel'},{text:'Import करें',onPress:()=>runBusy(async()=>{ const summary=await importAdminTourismDestinations(tourismMasterDataV129); setRoleItems(await getAdminTourismDestinations() || []); Alert.alert('Import पूरा',`कुल ${summary.total} · नए जोड़े ${summary.inserted} · पहले से मौजूद/छोड़े ${summary.skipped}। सभी नए रिकॉर्ड Draft हैं।`); })}])} />
        </View>
        {visibleDestinations.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <View style={{ flexDirection:'row', justifyContent:'space-between', alignItems:'center', flexWrap:'wrap', gap:8 }}>
            <Text style={styles.cardTitle}>{item.name}</Text>
            <View style={{ backgroundColor:item.status === 'published' ? '#E8F5EC' : '#FFF2E5', paddingHorizontal:10, paddingVertical:5, borderRadius:18 }}>
              <Text style={{ color:item.status === 'published' ? '#24734B' : '#99530D', fontSize:10, fontWeight:'900' }}>{String(item.status || 'draft').toUpperCase()}</Text>
            </View>
          </View>
          <View style={{ backgroundColor:'#F2F7FB', borderRadius:10, padding:10, marginTop:8 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'800' }}>{item.mandal === 'garhwal' ? 'गढ़वाल' : 'कुमाऊँ'} · {item.district} · {item.locality || 'Locality नहीं'}</Text>
            <Text style={styles.cardSub}>Terrain: {item.terrain} · Category: {item.category}</Text>
          </View>
          <Text style={styles.cardSub}>ऊँचाई: {item.altitude_m ? `${item.altitude_m} मीटर` : '—'} · ट्रेक: {item.trek_distance_km ? `${item.trek_distance_km} km` : '—'}</Text>
          <View style={{ flexDirection:'row', flexWrap:'wrap', gap:7, marginTop:8 }}>
            <Button title="Edit" onPress={() => { setForm({...item, altitude_m:item.altitude_m == null ? '' : String(item.altitude_m), trek_distance_km:item.trek_distance_km == null ? '' : String(item.trek_distance_km)}); go('tourismDestinationForm'); }} />
            {item.status !== 'published' ? <Button title="Publish" onPress={() => runBusy(async () => { await setAdminTourismDestinationStatus(item.id,'published'); setRoleItems(await getAdminTourismDestinations() || []); })} /> : <Button title="Unpublish / Draft" color="#B3261E" onPress={() => runBusy(async () => { await setAdminTourismDestinationStatus(item.id,'draft'); setRoleItems(await getAdminTourismDestinations() || []); })} />}
          </View>
        </View>)}
        {!visibleDestinations.length ? <Text style={styles.empty}>{roleItems.length ? 'इन फ़िल्टर से कोई पर्यटन स्थल नहीं मिला।' : 'अभी कोई पर्यटन स्थल उपलब्ध नहीं है।'}</Text> : null}
        <Button title="पर्यटन स्थल सूची Refresh करें" color={ADMIN_SKY} onPress={() => runBusy(async () => setRoleItems(await getAdminTourismDestinations() || []))} />
      </>;
    }
    if (page === 'tourismDestinationForm') {
      const choices = (field, values) => <View style={{marginBottom:10}}><Text style={styles.fieldLabel}>{field === 'mandal' ? 'मंडल' : field === 'category' ? 'पर्यटन श्रेणी' : field === 'terrain' ? 'Terrain' : 'Publish Status'}</Text><View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{values.map(([value,labelText]) => <TouchableOpacity key={value} accessibilityRole="button" style={[styles.card,{padding:10,borderWidth:1,borderColor:form[field]===value?GREEN:'#ddd'}]} onPress={() => update(field,value)}><Text style={styles.cardTitle}>{form[field]===value?'✓ ':''}{labelText}</Text></TouchableOpacity>)}</View></View>;
      return <><Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>नया / Edit पर्यटन स्थल</Text>
        {renderField('name')}{renderField('slug')}
        {choices('mandal',[['garhwal','गढ़वाल'],['kumaon','कुमाऊँ']])}
        {renderField('district')}{renderField('locality')}
        {choices('category',[['religious','धार्मिक स्थल'],['lake','झील'],['waterfall','झरना'],['trek','ट्रेक'],['glacier','ग्लेशियर'],['valley','घाटी'],['wildlife','वन्यजीव'],['heritage','ऐतिहासिक'],['village','गाँव'],['viewpoint','दृश्य स्थल'],['adventure','एडवेंचर'],['other','अन्य']])}
        {choices('terrain',[['plain','Plain'],['hilly','Hilly']])}
        {renderField('description')}{renderField('altitude_m','numeric')}{renderField('road_access')}{renderField('trek_distance_km','numeric')}{renderField('source_url')}
        {choices('status',[['draft','Draft'],['published','Published']])}
        <Button title="पर्यटन स्थल सेव करें" onPress={() => runBusy(async () => {
          if (!String(form.name || '').trim() || !String(form.slug || '').trim() || !String(form.district || '').trim()) throw new Error('नाम, Slug और जिला जरूरी हैं।');
          if (!['garhwal','kumaon'].includes(form.mandal)) throw new Error('गढ़वाल या कुमाऊँ मंडल चुनें।');
          if (!form.category || !['plain','hilly'].includes(form.terrain)) throw new Error('पर्यटन श्रेणी और Terrain चुनें।');
          for (const field of ['altitude_m','trek_distance_km']) if (form[field] !== '' && form[field] != null && (!Number.isFinite(Number(form[field])) || Number(form[field]) < 0)) throw new Error('ऊँचाई और ट्रेक दूरी शून्य या उससे अधिक संख्या होनी चाहिए।');
          await saveAdminTourismDestination(form);
          setForm({}); setRoleItems(await getAdminTourismDestinations() || []); go('tourismDestinationsList');
          Alert.alert('पर्यटन स्थल सेव', 'पर्यटन स्थल सेव हो गया। Publish स्थिति के अनुसार ग्राहक इसे देख पाएँगे।');
        })} />
      </>;
    }
    if (page === 'vehicleManagementList') {
      const filters = [{id:'all',label:'All Vehicles'},{id:'scooter',label:'Scooter / Scooty'},{id:'bike',label:'Bike'},{id:'auto',label:'Auto'},{id:'car',label:'Car'}];
      const visibleVehicles = (roleItems || []).filter(item => {
        const category = String(item.category || '').toLowerCase();
        const query = adminVehicleSearch.trim().toLowerCase();
        const matchesSearch = !query || [item.registration_number,item.make_model,item.driver_name,item.driver_phone,item.category,item.vehicle_id].some(value => String(value || '').toLowerCase().includes(query));
        const matchesCategory = adminVehicleCategoryFilter === 'all' || (adminVehicleCategoryFilter === 'car' ? category === 'car' || category.includes('car') : category === adminVehicleCategoryFilter || category.includes(adminVehicleCategoryFilter));
        const status = String(item.verification_status || 'pending').toLowerCase();
        const matchesStatus = adminVehicleStatusFilter === 'all' || status === adminVehicleStatusFilter;
        const matchesActive = adminVehicleActiveFilter === 'all' || (adminVehicleActiveFilter === 'active' ? item.active === true : item.active !== true);
        return matchesSearch && matchesCategory && matchesStatus && matchesActive;
      });
      const filterButton = (label, value, current, setter) => <TouchableOpacity key={value} accessibilityRole="button" onPress={() => setter(value)} style={{paddingHorizontal:11,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:current===value?ADMIN_DEEP:'#CBDCE8',backgroundColor:current===value?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:6}}><Text style={{fontSize:12,fontWeight:'800',color:current===value?ADMIN_DEEP:'#475569'}}>{current===value?'✓ ':''}{label}</Text></TouchableOpacity>;
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Vehicle / Scooter / Bike Management</Text>
        <Text style={styles.cardSub}>सभी registered vehicles का inventory, Driver, RC passenger capacity, verification और active status। Pending RC approval के लिए अलग सुरक्षित verification workflow लागू रहेगा।</Text>
        <TextInput testID="dsafar-admin-vehicle-search" style={[styles.input,{marginTop:12,marginBottom:10}]} value={adminVehicleSearch} onChangeText={setAdminVehicleSearch} placeholder={lang==='hi'?"वाहन नंबर, मॉडल या ड्राइवर खोजें":"Search vehicle number, model or driver"} placeholderTextColor={FORM_HINT_COLOR} accessibilityLabel="Search vehicles by registration, model, driver or mobile" />
        <Text style={styles.fieldLabel}>Vehicle Category / वाहन श्रेणी</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
          {filters.map(filter => filterButton(filter.label,filter.id,adminVehicleCategoryFilter,setAdminVehicleCategoryFilter))}
        </View>
        <Text style={[styles.fieldLabel,{marginTop:8}]}>Verification Status / जाँच स्थिति</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
          {filterButton('सभी','all',adminVehicleStatusFilter,setAdminVehicleStatusFilter)}
          {filterButton('Pending','pending',adminVehicleStatusFilter,setAdminVehicleStatusFilter)}
          {filterButton('Approved','approved',adminVehicleStatusFilter,setAdminVehicleStatusFilter)}
          {filterButton('Rejected','rejected',adminVehicleStatusFilter,setAdminVehicleStatusFilter)}
        </View>
        <Text style={[styles.fieldLabel,{marginTop:8}]}>Vehicle Active Status</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
          {filterButton('सभी','all',adminVehicleActiveFilter,setAdminVehicleActiveFilter)}
          {filterButton('Active','active',adminVehicleActiveFilter,setAdminVehicleActiveFilter)}
          {filterButton('Inactive','inactive',adminVehicleActiveFilter,setAdminVehicleActiveFilter)}
        </View>
        <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:8,marginBottom:8}}>
          <Text style={styles.cardTitle}>कुल परिणाम: {visibleVehicles.length}</Text>
          <Button title="Refresh" color="#4267A5" onPress={() => loadAdminSection('vehicleManagement')} />
        </View>
        {visibleVehicles.map(item => <View key={item.vehicle_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.category || 'Vehicle'} · {item.make_model || 'Model not set'}</Text>
          <Text style={[styles.cardSub,{fontWeight:'800',color:item.verification_status==='approved'?SUCCESS:item.verification_status==='rejected'?'#B3261E':ADMIN_DEEP}]}>Verification: {item.verification_status || 'pending'} · {item.active ? 'Active' : 'Inactive'}</Text>
          <Text style={styles.cardSub}>Registration Number: {item.registration_number || '—'}</Text>
          <Text style={styles.cardSub}>Driver: {item.driver_name || '—'} · Mobile: {item.driver_phone || '—'}</Text>
          <View style={{marginTop:9,padding:10,backgroundColor:'#F3F8FC',borderRadius:9}}>
            <Text style={styles.cardSub}>Driver-entered Seats: {item.seats ?? '—'} · RC Passenger Capacity: {item.rc_passenger_capacity ?? 'Not verified'}</Text>
            <Text style={styles.cardSub}>Fuel Type: {item.fuel_type || '—'}</Text>
          </View>
          {item.review_note ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>Review Note: {item.review_note}</Text> : null}
          {item.verification_status === 'pending' ? <Button title="Open Pending RC / Vehicle Review" color={ORANGE} onPress={() => loadAdminSection('driverVehicleReview')} /> : null}
        </View>)}
        {!visibleVehicles.length ? <Text style={styles.empty}>{(roleItems || []).length ? 'इन Search और Filters में कोई Vehicle नहीं मिला।' : 'अभी कोई Vehicle record नहीं है।'}</Text> : null}
      </>;
    }
    if (page === 'driverManagementList') {
      const allDrivers = Array.isArray(roleItems) ? roleItems : [];
      const driverRows = allDrivers.filter(item => {
        const status = String(item.verification_status || 'pending').toLowerCase();
        const districts = Array.isArray(item.selected_districts) ? item.selected_districts.join(' ') : String(item.selected_districts || '');
        const query = adminDriverSearch.trim().toLowerCase();
        const matchesSearch = !query || [item.full_name, item.phone, item.user_id, districts].some(value => String(value || '').toLowerCase().includes(query));
        const matchesStatus = adminDriverStatusFilter === 'all' || status === adminDriverStatusFilter;
        const matchesOnline = adminDriverOnlineFilter === 'all' || (adminDriverOnlineFilter === 'online' ? item.online === true : item.online !== true);
        return matchesSearch && matchesStatus && matchesOnline;
      });
      const driverCount = status => allDrivers.filter(item => String(item.verification_status || 'pending').toLowerCase() === status).length;
      const filterButton = (label, value, current, setter) => <TouchableOpacity key={value} accessibilityRole="button" onPress={() => setter(value)} style={{paddingHorizontal:11,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:current===value?ADMIN_SKY:'#CBDCE8',backgroundColor:current===value?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:7}}><Text style={{fontSize:12,fontWeight:'800',color:current===value?ADMIN_DEEP:'#475569'}}>{current===value?'✓ ':''}{label}</Text></TouchableOpacity>;
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:20, padding:16, marginBottom:14, borderBottomWidth:5, borderBottomColor:ADMIN_ORANGE }}>
          <Text style={{ color:'#FFFFFF', fontSize:20, fontWeight:'900' }}>🚘 Driver Management</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:3 }}>ड्राइवर प्रोफाइल · उपलब्धता · Verification</Text>
          <Text style={{ color:'#FFFFFF', fontSize:12, lineHeight:18, marginTop:9 }}>Driver की प्रोफाइल, उपलब्धता और verification स्थिति देखें। Approval और Suspend पर मौजूदा server-side सुरक्षा जाँच लागू रहेगी।</Text>
          <View style={{ flexDirection:'row', gap:7, marginTop:12 }}>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:9 }}><Text style={{ color:'#587184', fontSize:10, fontWeight:'700' }}>कुल Driver</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{allDrivers.length}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:9 }}><Text style={{ color:'#247747', fontSize:10, fontWeight:'700' }}>Approved</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{driverCount('approved')}</Text></View>
            <View style={{ flex:1, backgroundColor:'#FFFFFF', borderRadius:12, padding:9 }}><Text style={{ color:'#B3261E', fontSize:10, fontWeight:'700' }}>Pending</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900' }}>{driverCount('pending')}</Text></View>
          </View>
        </View>
        <View style={{ backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderRadius:17, padding:13, marginBottom:13 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900', marginBottom:8 }}>🔎 Driver खोजें</Text>
          <TextInput testID="dsafar-admin-driver-search" style={[styles.input,{backgroundColor:'#F9FCFE',marginBottom:12}]} value={adminDriverSearch} onChangeText={setAdminDriverSearch} placeholder={lang==='hi'?"नाम, मोबाइल या जिला खोजें":"Search name, mobile or district"} placeholderTextColor={FORM_HINT_COLOR} accessibilityLabel="Search drivers by name, mobile, user ID or district" />
          <Text style={styles.fieldLabel}>Verification Status / स्थिति</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
            {filterButton('सभी','all',adminDriverStatusFilter,setAdminDriverStatusFilter)}
            {filterButton('Pending','pending',adminDriverStatusFilter,setAdminDriverStatusFilter)}
            {filterButton('Approved','approved',adminDriverStatusFilter,setAdminDriverStatusFilter)}
            {filterButton('Rejected','rejected',adminDriverStatusFilter,setAdminDriverStatusFilter)}
            {filterButton('Suspended','suspended',adminDriverStatusFilter,setAdminDriverStatusFilter)}
          </View>
          <Text style={[styles.fieldLabel,{marginTop:7}]}>Availability / ऑनलाइन स्थिति</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
            {filterButton('सभी','all',adminDriverOnlineFilter,setAdminDriverOnlineFilter)}
            {filterButton('Online','online',adminDriverOnlineFilter,setAdminDriverOnlineFilter)}
            {filterButton('Offline','offline',adminDriverOnlineFilter,setAdminDriverOnlineFilter)}
          </View>
          <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:5}}>
            <Text style={{color:ADMIN_DEEP,fontSize:13,fontWeight:'900'}}>कुल परिणाम: {driverRows.length}</Text>
            <Button title="↻ Refresh" color={ADMIN_SKY} onPress={() => loadAdminSection('driverManagement')} />
          </View>
        </View>
        {driverRows.map(item => <View key={item.user_id} style={{backgroundColor:'#FFFFFF',borderWidth:1,borderColor:'#DCE7EF',borderLeftWidth:4,borderLeftColor:ADMIN_ORANGE,borderRadius:17,padding:14,marginBottom:12,elevation:2,shadowColor:ADMIN_DEEP,shadowOpacity:0.05,shadowRadius:4,shadowOffset:{width:0,height:2}}}>
          <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginBottom:8}}>
            <View style={{flex:1,paddingRight:8}}>
              <Text style={{color:ADMIN_DEEP,fontSize:16,fontWeight:'900'}}>{item.full_name || 'Driver'}</Text>
              <Text style={{color:'#718596',fontSize:10,marginTop:3}}>DRIVER PROFILE</Text>
            </View>
            <View style={{backgroundColor:item.verification_status==='approved'?'#E7F6ED':item.verification_status==='suspended'?'#FCECEC':'#FFF4E8',borderRadius:10,paddingHorizontal:9,paddingVertical:6}}>
              <Text style={{fontSize:10,fontWeight:'900',color:item.verification_status==='approved'?'#247747':item.verification_status==='suspended'?'#B3261E':'#A65B16'}}>{String(item.verification_status || 'pending').toUpperCase()}</Text>
            </View>
          </View>
          <View style={{backgroundColor:'#F6FAFD',borderRadius:12,padding:10,marginBottom:9}}>
            <Text style={styles.cardSub}>संपर्क: {item.phone || '—'}</Text>
            <Text style={styles.cardSub}>User ID: {item.user_id || '—'}</Text>
            <Text style={styles.cardSub}>उपलब्धता: {item.online ? 'Online' : 'Offline'} · पंजीकरण: {item.created_at ? new Date(item.created_at).toLocaleString() : '—'}</Text>
            <Text style={styles.cardSub}>जिले: {(Array.isArray(item.selected_districts) ? item.selected_districts : []).join(', ') || '—'}</Text>
          </View>
          <View style={{flexDirection:'row',gap:7,marginBottom:8}}>
            <View style={{flex:1,backgroundColor:'#EAF5FB',borderRadius:10,padding:9}}><Text style={{color:'#587184',fontSize:10,fontWeight:'700'}}>कुल वाहन</Text><Text style={{color:ADMIN_DEEP,fontSize:17,fontWeight:'900'}}>{item.vehicle_count ?? 0}</Text></View>
            <View style={{flex:1,backgroundColor:'#EAF5FB',borderRadius:10,padding:9}}><Text style={{color:'#587184',fontSize:10,fontWeight:'700'}}>Approved Active</Text><Text style={{color:ADMIN_DEEP,fontSize:17,fontWeight:'900'}}>{item.approved_vehicle_count ?? 0}</Text></View>
            <View style={{flex:1,backgroundColor:'#FFF4E8',borderRadius:10,padding:9}}><Text style={{color:'#A65B16',fontSize:10,fontWeight:'700'}}>Pending Docs</Text><Text style={{color:ADMIN_DEEP,fontSize:17,fontWeight:'900'}}>{item.pending_document_count ?? 0}</Text></View>
          </View>
          {item.review_note ? <Text style={[styles.cardSub,{color:'#B3261E',marginBottom:7}]}>Admin Note: {item.review_note}</Text> : null}
          {item.verification_status !== 'approved' ? <Button title="Approve / Reactivate" color={GREEN} onPress={() => runBusy(async () => { await setAdminDriverStatus(item.user_id,'approved'); setRoleItems(await getAdminDriverManagementList() || []); })} /> : <>
            <TextInput fieldTitle={lang==='hi'?"निलंबन का कारण":"Suspension reason"} style={[styles.input,{marginTop:8}]} value={form[`driver_suspend_${item.user_id}`] || ''} onChangeText={value => update(`driver_suspend_${item.user_id}`,value)} placeholder={lang==='hi'?"निलंबित करने का स्पष्ट कारण लिखें":"Write the reason for suspension"} />
            <Button title="Suspend Driver" color="#B3261E" onPress={() => runBusy(async () => { const note=String(form[`driver_suspend_${item.user_id}`] || '').trim(); if(note.length<5) throw new Error('Suspend करने का कारण कम-से-कम 5 अक्षर लिखें।'); await setAdminDriverStatus(item.user_id,'suspended',note); setRoleItems(await getAdminDriverManagementList() || []); })} />
          </>}
        </View>)}
        {!allDrivers.length ? <Text style={styles.empty}>अभी कोई Driver profile नहीं है।</Text> : null}
        {!!allDrivers.length && !driverRows.length ? <Text style={styles.empty}>इन Search और Filters में कोई Driver नहीं मिला।</Text> : null}
      </>;
    }
    if (page === 'hotelManagementList') {
      const allHotels = Array.isArray(roleItems) ? roleItems : [];
      const hotelRows = allHotels.filter(item => {
        const query = adminHotelSearch.trim().toLowerCase();
        const status = String(item.approval_status || 'pending').toLowerCase();
        const category = String(item.category || '').toLowerCase();
        const matchesSearch = !query || [item.hotel_name,item.address,item.owner_name,item.owner_phone,item.registration_number,item.hotel_id].some(value => String(value || '').toLowerCase().includes(query));
        const matchesStatus = adminHotelStatusFilter === 'all' || status === adminHotelStatusFilter;
        const matchesCategory = adminHotelCategoryFilter === 'all' || (adminHotelCategoryFilter === 'homestay' ? category.includes('homestay') : category.includes('hotel') && !category.includes('homestay'));
        return matchesSearch && matchesStatus && matchesCategory;
      });
      const hotelCount = status => allHotels.filter(item => String(item.approval_status || 'pending').toLowerCase() === status).length;
      const hotelFilterButton = (label, value, current, setter) => <TouchableOpacity key={value} accessibilityRole="button" onPress={() => setter(value)} style={{paddingHorizontal:11,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:current===value?ADMIN_SKY:'#CBDCE8',backgroundColor:current===value?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:7}}><Text style={{fontSize:12,fontWeight:'800',color:current===value?ADMIN_DEEP:'#475569'}}>{current===value?'✓ ':''}{label}</Text></TouchableOpacity>;
      return <>
        <View style={{backgroundColor:ADMIN_SKY,borderRadius:20,padding:16,marginBottom:14,borderBottomWidth:5,borderBottomColor:ADMIN_ORANGE}}>
          <Text style={{color:'#FFFFFF',fontSize:20,fontWeight:'900'}}>🏨 Hotel / Homestay Management</Text>
          <Text style={{color:'#EAF5FB',fontSize:12,marginTop:4}}>Property Registration · Verification · Approval</Text>
          <Text style={{color:'#FFFFFF',fontSize:12,lineHeight:18,marginTop:9}}>सभी होटल और होमस्टे रिकॉर्ड की approval स्थिति। Approve करने पर मौजूदा backend document, photo और inventory requirements दोबारा जाँचेगा।</Text>
          <View style={{flexDirection:'row',gap:7,marginTop:12}}>
            <View style={{flex:1,backgroundColor:'#FFFFFF',borderRadius:12,padding:9}}><Text style={{color:'#587184',fontSize:10,fontWeight:'700'}}>कुल रिकॉर्ड</Text><Text style={{color:ADMIN_DEEP,fontSize:22,fontWeight:'900'}}>{allHotels.length}</Text></View>
            <View style={{flex:1,backgroundColor:'#FFFFFF',borderRadius:12,padding:9}}><Text style={{color:'#247747',fontSize:10,fontWeight:'700'}}>Approved</Text><Text style={{color:ADMIN_DEEP,fontSize:22,fontWeight:'900'}}>{hotelCount('approved')}</Text></View>
            <View style={{flex:1,backgroundColor:'#FFFFFF',borderRadius:12,padding:9}}><Text style={{color:'#A65B16',fontSize:10,fontWeight:'700'}}>Pending</Text><Text style={{color:ADMIN_DEEP,fontSize:22,fontWeight:'900'}}>{hotelCount('pending')}</Text></View>
          </View>
        </View>
        <View style={{backgroundColor:'#FFFFFF',borderWidth:1,borderColor:'#DCE7EF',borderRadius:17,padding:13,marginBottom:13}}>
          <Text style={{color:ADMIN_DEEP,fontSize:15,fontWeight:'900',marginBottom:8}}>🔎 Hotel / Homestay खोजें</Text>
          <TextInput testID="dsafar-admin-hotel-search" style={[styles.input,{backgroundColor:'#F9FCFE',marginBottom:12}]} value={adminHotelSearch} onChangeText={setAdminHotelSearch} placeholder={lang==='hi'?"होटल, पता, मालिक या मोबाइल खोजें":"Search hotel, address, owner or mobile"} placeholderTextColor={FORM_HINT_COLOR} accessibilityLabel="Search hotels by name, address, owner, mobile or registration" />
          <Text style={styles.fieldLabel}>Approval Status / मंजूरी स्थिति</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
            {hotelFilterButton('सभी','all',adminHotelStatusFilter,setAdminHotelStatusFilter)}
            {hotelFilterButton('Pending','pending',adminHotelStatusFilter,setAdminHotelStatusFilter)}
            {hotelFilterButton('Approved','approved',adminHotelStatusFilter,setAdminHotelStatusFilter)}
            {hotelFilterButton('Rejected','rejected',adminHotelStatusFilter,setAdminHotelStatusFilter)}
            {hotelFilterButton('Suspended','suspended',adminHotelStatusFilter,setAdminHotelStatusFilter)}
          </View>
          <Text style={[styles.fieldLabel,{marginTop:7}]}>Property Type / संपत्ति प्रकार</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
            {hotelFilterButton('सभी','all',adminHotelCategoryFilter,setAdminHotelCategoryFilter)}
            {hotelFilterButton('Hotel','hotel',adminHotelCategoryFilter,setAdminHotelCategoryFilter)}
            {hotelFilterButton('Homestay','homestay',adminHotelCategoryFilter,setAdminHotelCategoryFilter)}
          </View>
          <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:5}}>
            <Text style={{color:ADMIN_DEEP,fontSize:13,fontWeight:'900'}}>Filter के बाद: {hotelRows.length}</Text>
            <Button title="↻ List Refresh करें" color={ADMIN_SKY} onPress={() => loadAdminSection('hotelManagement')} />
          </View>
        </View>
        {hotelRows.map(item => <View key={item.hotel_id} style={{backgroundColor:'#FFFFFF',borderWidth:1,borderColor:'#DCE7EF',borderLeftWidth:4,borderLeftColor:ADMIN_ORANGE,borderRadius:17,padding:14,marginBottom:12,elevation:2,shadowColor:ADMIN_DEEP,shadowOpacity:0.05,shadowRadius:4,shadowOffset:{width:0,height:2}}}>
          <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginBottom:8}}>
            <View style={{flex:1,paddingRight:8}}><Text style={{color:ADMIN_DEEP,fontSize:16,fontWeight:'900'}}>{item.hotel_name || 'Hotel'}</Text><Text style={{color:'#718596',fontSize:10,marginTop:3}}>PROPERTY PROFILE · {item.category || 'Hotel / Homestay'}</Text></View>
            <View style={{backgroundColor:item.approval_status==='approved'?'#E7F6ED':item.approval_status==='rejected'||item.approval_status==='suspended'?'#FCECEC':'#FFF4E8',borderRadius:10,paddingHorizontal:9,paddingVertical:6}}><Text style={{fontSize:10,fontWeight:'900',color:item.approval_status==='approved'?'#247747':item.approval_status==='rejected'||item.approval_status==='suspended'?'#B3261E':'#A65B16'}}>{String(item.approval_status || 'pending').toUpperCase()}</Text></View>
          </View>
          <View style={{backgroundColor:'#F6FAFD',borderRadius:12,padding:10,marginBottom:9}}>
            <Text style={styles.cardSub}>पता: {item.address || '—'}</Text>
            <Text style={styles.cardSub}>Owner: {item.owner_name || '—'} · Mobile: {item.owner_phone || '—'}</Text>
            <Text style={styles.cardSub}>Registration: {item.registration_number || '—'}</Text>
            <Text style={styles.cardSub}>Hotel ID: {item.hotel_id || '—'} · Created: {item.created_at ? new Date(item.created_at).toLocaleString() : '—'}</Text>
          </View>
          <TextInput fieldTitle={lang==='hi'?"जाँच / Reject / Suspend का कारण":"Review / reject / suspend reason"} style={[styles.input,{backgroundColor:'#F9FCFE',marginBottom:8}]} value={form[`hotel_admin_note_${item.hotel_id}`] || ''} onChangeText={value => update(`hotel_admin_note_${item.hotel_id}`,value)} placeholder={lang==='hi'?"जैसे: पंजीकरण प्रमाणपत्र दोबारा माँगा":"E.g. Registration certificate needs resubmission"} />
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
            {item.approval_status !== 'approved' ? <Button title="Approve" color={GREEN} onPress={() => runBusy(async () => { await setAdminHotelStatus(item.hotel_id,'approved',form[`hotel_admin_note_${item.hotel_id}`] || null); setRoleItems(await getAdminHotelManagementList() || []); })} /> : <Button title="Suspend" color="#B3261E" onPress={() => runBusy(async () => { await setAdminHotelStatus(item.hotel_id,'suspended',form[`hotel_admin_note_${item.hotel_id}`] || null); setRoleItems(await getAdminHotelManagementList() || []); })} />}
            {item.approval_status !== 'rejected' ? <Button title="Reject" color="#777" onPress={() => runBusy(async () => { const note=String(form[`hotel_admin_note_${item.hotel_id}`] || '').trim(); if(note.length<5) throw new Error('Reject करने का कारण कम-से-कम 5 अक्षर लिखें।'); await setAdminHotelStatus(item.hotel_id,'rejected',note); setRoleItems(await getAdminHotelManagementList() || []); })} /> : null}
          </View>
        </View>)}
        {!allHotels.length ? <Text style={styles.empty}>अभी कोई Hotel / Homestay record नहीं है।</Text> : null}
        {!!allHotels.length && !hotelRows.length ? <Text style={styles.empty}>इन Search और Filters में कोई Hotel / Homestay record नहीं मिला।</Text> : null}
      </>;
    }
    if (page === 'sharingBookingsList') {
      const sharingRows = roleItems || [];
      const sharingTrips = new Set(sharingRows.map(row => row.trip_id).filter(Boolean)).size;
      const sharingBookings = sharingRows.filter(row => !!row.booking_id).length;
      const sharingPending = sharingRows.filter(row => ['pending','requested'].includes(String(row.booking_status || '').toLowerCase())).length;
      const sharingSeatsBooked = sharingRows.reduce((sum,row) => sum + Number(row.seats_booked || 0),0);
      return <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:16, borderBottomWidth:4, borderBottomColor:ADMIN_ORANGE, padding:15, marginBottom:12 }}>
          <Text style={{ color:'#FFFFFF', fontSize:19, fontWeight:'900' }}>🚐 Sharing Taxi Monitor</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>प्रकाशित Outstation Trips, Customer Seats और Home Pickup भुगतान की निगरानी।</Text>
        </View>
        <View style={{ flexDirection:'row', flexWrap:'wrap', justifyContent:'space-between', marginBottom:5 }}>
          {[{label:'Published Trips',value:sharingTrips},{label:'Customer Bookings',value:sharingBookings},{label:'Pending Requests',value:sharingPending},{label:'Booked Seats',value:sharingSeatsBooked}].map((stat,index)=><View key={stat.label} style={{ width:'48.5%', backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderTopWidth:3, borderTopColor:index===2?ADMIN_ORANGE:ADMIN_SKY, borderRadius:13, padding:11, marginBottom:9 }}>
            <Text style={{ color:'#607D91', fontSize:11, fontWeight:'700' }}>{stat.label}</Text><Text style={{ color:ADMIN_DEEP, fontSize:22, fontWeight:'900', marginTop:3 }}>{stat.value}</Text>
          </View>)}
        </View>
        <View style={{ backgroundColor:'#F1F8FC', borderRadius:12, padding:11, marginBottom:10 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'700' }}>कुल Monitoring Records: {sharingRows.length} · यह स्क्रीन read-only है; Booking decisions Driver/Customer workflows से ही होंगे।</Text>
          <Button title="↻ Sharing Bookings Refresh करें" color={ADMIN_SKY} onPress={() => loadAdminSection('sharingBookings')} />
        </View>
        {sharingRows.map((item,index) => <View key={item.trip_id+'-'+(item.booking_id || 'trip')} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <View style={{ backgroundColor:'#EAF5FB', borderRadius:11, padding:10, marginBottom:7 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:11, fontWeight:'800' }}>TRIP ROUTE</Text>
            <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900', marginTop:3 }}>{item.pickup || '—'} → {item.drop_location || '—'}</Text>
            <Text style={{ color:'#456477', fontSize:11, marginTop:4 }}>Trip ID: {item.trip_id || '—'} · Status: {item.trip_status || '—'}</Text>
          </View>
          <Text style={[styles.cardSub,{fontWeight:'800',color:ADMIN_DEEP}]}>🕒 DEPARTURE & DRIVER</Text>
          <Text style={styles.cardSub}>Departure: {item.departure_at ? new Date(item.departure_at).toLocaleString() : '—'} · Booking: {item.booking_status || 'No booking'}</Text>
          <Text style={styles.cardSub}>Driver: {item.driver_name || '—'} · {item.driver_phone || '—'}</Text>
          <Text style={styles.cardSub}>Vehicle: {item.vehicle_model || '—'} / {item.vehicle_registration || '—'}</Text>
          {item.booking_id ? <>
            <View style={{ backgroundColor:'#F6F9FC', borderRadius:10, padding:10, marginTop:8 }}>
              <Text style={{ color:ADMIN_DEEP, fontSize:11, fontWeight:'800' }}>CUSTOMER BOOKING</Text>
              <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'800', marginTop:3 }}>Booking ID: {item.booking_id}</Text>
              <Text style={styles.cardSub}>Customer: {item.customer_name || '—'} · {item.customer_phone || '—'}</Text>
              <Text style={styles.cardSub}>Seats: {item.seats_booked ?? '—'} · Fare: {item.amount == null ? '—' : `₹${Number(item.amount).toLocaleString('en-IN')}`} · Per seat: {item.fare_per_seat == null ? '—' : `₹${item.fare_per_seat}`}</Text>
            </View>
            <Text style={[styles.cardSub,{fontWeight:'800',color:ADMIN_DEEP,marginTop:8}]}>🏠 HOME PICKUP & PAYMENT</Text>
            <Text style={styles.cardSub}>Pickup option: {item.pickup_option || '—'} {item.home_pickup_address ? `· ${item.home_pickup_address}` : ''}</Text>
            <Text style={styles.cardSub}>Advance: {item.home_pickup_advance == null ? '—' : `₹${item.home_pickup_advance}`} · Payment: {item.advance_payment_status || '—'}</Text>
            <Text style={styles.cardSub}>Refund: {item.advance_refund_status || '—'} {item.advance_refund_due != null ? `· Due ₹${item.advance_refund_due}` : ''}</Text>
            {item.customer_phone ? <Button title="Customer Call" color={ADMIN_SKY} onPress={() => Linking.openURL(`tel:${item.customer_phone}`)} /> : null}
            <View style={{marginTop:9,padding:10,borderRadius:10,backgroundColor:'#F4FAFF',borderWidth:1,borderColor:'#DCE7EF'}}>
              <Text style={{color:ADMIN_DEEP,fontWeight:'900',fontSize:12}}>PASSENGER & INSURANCE MANIFEST</Text>
              {adminSharingPassengerRows.filter(passenger => passenger.booking_id === item.booking_id).map(passenger => <View key={passenger.passenger_id} style={{paddingVertical:7,borderBottomWidth:1,borderBottomColor:'#E3EBF1'}}>
                <Text style={{color:ADMIN_DEEP,fontWeight:'800'}}>Seat {passenger.seat_code} · {passenger.full_name}</Text>
                <Text style={styles.cardSub}>Age: {passenger.age} · Gender: {passenger.gender} · Phone: {passenger.phone}</Text>
                <Text style={styles.cardSub}>Insurance: {passenger.insurance_status || 'unknown'} · Provider: {passenger.provider_key || '—'}</Text>
                <Text style={styles.cardSub}>Policy Reference: {passenger.policy_reference || 'अभी जारी नहीं'}{passenger.issued_at ? ' · Issued: '+new Date(passenger.issued_at).toLocaleString() : ''}</Text>
              </View>)}
              {!adminSharingPassengerRows.some(passenger => passenger.booking_id === item.booking_id) ? <Text style={styles.cardSub}>Passenger manifest उपलब्ध नहीं है। यह पुरानी Booking हो सकती है या Insurance migration अभी लागू नहीं हुई है।</Text> : null}
            </View>
          </> : <Text style={[styles.cardSub,{marginTop:8}]}>अभी इस Trip पर कोई Customer Booking नहीं है।</Text>}
          <View style={{ backgroundColor:'#FFF6ED', borderRadius:10, padding:10, marginTop:8 }}>
            <Text style={{ color:'#8A4B12', fontSize:11, fontWeight:'800' }}>SEAT INVENTORY & ROUTE FARE</Text>
            <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'800', marginTop:3 }}>Available: {item.available_seats ?? '—'} / {item.total_seats ?? '—'} seats</Text>
            <Text style={{ color:'#6B5A4B', fontSize:12, marginTop:3 }}>Total Route Fare: {item.total_route_fare == null ? '—' : `₹${item.total_route_fare}`}</Text>
          </View>
          {item.driver_cancellation_reason ? <Text style={[styles.cardSub,{color:'#B3261E',marginTop:8}]}>Driver cancellation: {item.driver_cancellation_reason}</Text> : null}
          {item.driver_phone ? <Button title="Driver Call" color={ADMIN_SKY} onPress={() => Linking.openURL(`tel:${item.driver_phone}`)} /> : null}
        </View>)}
        {!sharingRows.length ? <Text style={styles.empty}>अभी कोई Sharing Trip या Booking record नहीं है।</Text> : null}
      </>;
    }
    if (page === 'parcelBookingsList') {
      const nextStatuses = { pending:['quoted','cancelled'], quoted:['accepted','cancelled'], accepted:['cancelled'] };
      const parcelCount = roleItems.length;
      const parcelStatusCount = status => roleItems.filter(item => String(item.status || '').toLowerCase() === status).length;
      const parcelCardStyle = [styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }];
      return <>
        <View style={{ backgroundColor:'#E7F4FB', borderRadius:16, padding:15, marginBottom:12, borderLeftWidth:5, borderLeftColor:ADMIN_ORANGE }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:20, fontWeight:'900' }}>Parcel Booking Management</Text>
          <Text style={{ color:'#426176', fontSize:12, marginTop:4 }}>Customer द्वारा चुनी गई Scheduled Trip पर Parcel assign है। Quote और status यहीं से manage करें।</Text>
          <View style={{ marginTop:10, alignSelf:'flex-start' }}>
            <Button title="Parcel List Refresh" color={ADMIN_SKY} onPress={() => runBusy(async () => { setRoleItems(await getAdminParcelBookings() || []); try { setAdminParcelOtpRows(await getAdminParcelOtpStatus() || []); setAdminParcelOtpLoadError(''); } catch (otpError) { setAdminParcelOtpRows([]); setAdminParcelOtpLoadError('Parcel सूची लोड हो गई, लेकिन OTP Audit रिपोर्ट उपलब्ध नहीं है। Admin RPC/Permission की जाँच करें।'); console.warn('Admin Parcel OTP report unavailable:', otpError?.message || otpError); } })}/>
          </View>
        </View>
        <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8, marginBottom:12 }}>
          {[{label:'TOTAL PARCELS',value:parcelCount,color:ADMIN_DEEP},{label:'PENDING',value:parcelStatusCount('pending'),color:'#A65B12'},{label:'QUOTED',value:parcelStatusCount('quoted'),color:'#126A9A'},{label:'IN TRANSIT',value:parcelStatusCount('in_transit')+parcelStatusCount('picked_up'),color:'#2456A6'},{label:'DELIVERED',value:parcelStatusCount('delivered'),color:'#24734B'}].map(stat => <View key={stat.label} style={{ flexGrow:1, flexBasis:'29%', backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderRadius:12, padding:10 }}>
            <Text style={{ color:'#64798A', fontSize:10, fontWeight:'800' }}>{stat.label}</Text>
            <Text style={{ color:stat.color, fontSize:21, fontWeight:'900', marginTop:3 }}>{stat.value}</Text>
          </View>)}
        </View>
        {roleItems.map(item => <View key={item.id} style={parcelCardStyle}>
          <View style={{ flexDirection:'row', justifyContent:'space-between', alignItems:'center', flexWrap:'wrap', gap:8 }}>
            <Text style={styles.cardTitle}>Parcel Booking · {item.id}</Text>
            <View style={{ backgroundColor:item.status === 'cancelled' ? '#FCE8E6' : item.status === 'delivered' ? '#E8F5EC' : '#FFF2E5', paddingHorizontal:10, paddingVertical:5, borderRadius:20 }}>
              <Text style={{ color:item.status === 'cancelled' ? '#B3261E' : item.status === 'delivered' ? '#24734B' : '#99530D', fontSize:11, fontWeight:'900' }}>{String(item.status || 'unknown').replace(/_/g,' ').toUpperCase()}</Text>
            </View>
          </View>
          <View style={{ backgroundColor:'#F2F7FB', borderRadius:11, padding:11, marginTop:10 }}>
            <Text style={{ color:'#39718F', fontSize:10, fontWeight:'900' }}>PARCEL ROUTE</Text>
            <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'800', marginTop:4 }}>{item.pickup || '—'} → {item.drop_location || '—'}</Text>
          </View>
          <View style={{ marginTop:10 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'900' }}>CUSTOMER & PARCEL DETAILS</Text>
            <Text style={styles.cardSub}>Customer ID: {item.customer_id || '—'}</Text>
            <Text style={styles.cardSub}>Parcel: {item.parcel_details?.description || '—'}</Text>
            <Text style={styles.cardSub}>Quoted price: {item.quoted_price == null ? 'अभी नहीं' : `₹${item.quoted_price}`}</Text>
          </View>
          <View style={{ backgroundColor:'#FFF6ED', borderRadius:11, padding:11, marginTop:10 }}>
            <Text style={{ color:'#8A4B12', fontSize:11, fontWeight:'900' }}>QUOTE & BOOKING STATUS</Text>
            {item.status === 'pending' ? renderField('parcel_quote_'+item.id,'numeric') : null}
            <View style={{ flexDirection:'row', flexWrap:'wrap', gap:7, marginTop:8 }}>
              {(nextStatuses[item.status] || []).map(st => <Button key={st} title={st} color={st === 'cancelled' ? '#B3261E' : ADMIN_SKY} onPress={() => runBusy(async () => { const price = form['parcel_quote_'+item.id] ?? item.quoted_price; if(st==='quoted' && !(Number(price)>0)) throw new Error('Quoted status से पहले सही कीमत दर्ज करें।'); await updateAdminParcelBooking(item.id,st,price); setRoleItems(await getAdminParcelBookings() || []); try { setAdminParcelOtpRows(await getAdminParcelOtpStatus() || []); setAdminParcelOtpLoadError(''); } catch (otpError) { setAdminParcelOtpRows([]); setAdminParcelOtpLoadError('Parcel सूची अपडेट हो गई, लेकिन OTP Audit रिपोर्ट उपलब्ध नहीं है। Admin RPC/Permission की जाँच करें।'); console.warn('Admin Parcel OTP report unavailable:', otpError?.message || otpError); } })} />)}
            </View>
            {['picked_up','in_transit'].includes(item.status) ? <Text style={[styles.cardSub,{color:'#2456A6',marginTop:8}]}>Pickup और Transit स्थिति केवल Driver के OTP workflow से बदलेगी।</Text> : null}
          </View>
          <View style={{ backgroundColor:'#F2F7FB', borderRadius:11, padding:11, marginTop:10 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'900' }}>PICKUP / DELIVERY OTP AUDIT</Text>
            {adminParcelOtpLoadError ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>{adminParcelOtpLoadError}</Text> : null}
            {adminParcelOtpRows.filter(challenge => challenge.parcel_booking_id === item.id).map((challenge,index) => <Text key={challenge.challenge_type+'-'+index} style={styles.cardSub}>
              {challenge.challenge_type}: {challenge.is_verified ? 'Verified' : challenge.is_expired ? 'Expired' : 'Pending'} · Attempts: {challenge.attempts ?? 0} · Expires: {challenge.expires_at ? new Date(challenge.expires_at).toLocaleString() : '—'} · Verified: {challenge.verified_at ? new Date(challenge.verified_at).toLocaleString() : '—'}
            </Text>)}
            {!adminParcelOtpRows.some(challenge => challenge.parcel_booking_id === item.id) ? <Text style={styles.cardSub}>अभी कोई OTP challenge record नहीं है।</Text> : null}
            <Text style={styles.cardSub}>Security: OTP code और hash Admin को नहीं दिखाए जाते।</Text>
          </View>
          {item.status === 'delivered' ? <View style={{ backgroundColor:'#EAF5EE', borderRadius:11, padding:11, marginTop:10 }}>
            <Text style={{ color:'#24734B', fontSize:12, fontWeight:'900' }}>DELIVERY CONFIRMATION & PROOF</Text>
            <Text style={styles.cardSub}>Delivered: {item.delivered_at ? new Date(item.delivered_at).toLocaleString() : 'Confirmed'} · Delivery Photo: {item.delivery_proof_path ? 'सुरक्षित' : 'नहीं'} · Receiver Signature: {item.delivery_signature_path ? 'सुरक्षित' : 'नहीं'}</Text>
            {item.delivery_proof_url ? <Image source={{uri:item.delivery_proof_url}} style={{width:'100%',height:140,borderRadius:10,marginTop:8}} resizeMode="contain" /> : null}
            {item.delivery_signature_url ? <Image source={{uri:item.delivery_signature_url}} style={{width:'100%',height:110,borderRadius:10,marginTop:8}} resizeMode="contain" /> : null}
          </View> : null}
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>अभी कोई Parcel Booking record नहीं है।</Text> : null}
      </>;
    }
    if (page === 'approvalsList') {
      return <><View style={{ marginBottom:10 }}><Button title="Approvals Refresh करें" color="#4267A5" onPress={() => loadAdminSection('approvals')} /></View><Text style={styles.cardSub}>Driver को Approve करने से पहले उसके अपने Save किए हुए Active Service Areas, Admin की क्षेत्र-सीमा, Aadhaar, Driving Licence, Live Photo और हर वाहन की RC, Pollution, Insurance, Fitness, Commercial Permit तथा कम-से-कम एक Approved Vehicle जाँचे जाएँगे। उत्तराखंड के सभी 13 जिले शामिल हैं। कमी होने पर सिस्टम Approval रोक देगा।</Text>{roleItems.filter(item => item._kind === 'driver').map(item => <View key={`${item._kind}-${item._id}`} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Text style={styles.cardTitle}>Driver · {item.name || item.user_id || item.id}</Text>
        <Text style={styles.cardSub}>{item.address || item.verification_status || item.approval_status || ''}</Text>
        {item._kind === 'driver' && item._approvalChecklist ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Driver Approval Checklist</Text>
          {['identity','license','live_photo'].map(doc => <Text key={doc} style={styles.cardSub}>Driver {doc.toUpperCase()}: {item._approvalChecklist.documents?.[doc] || 'missing'}</Text>)}
          {(item._approvalChecklist.vehicles || []).map(vehicle => <View key={vehicle.vehicle_id} style={{padding:8,borderWidth:1,borderColor:'#DCE7EF',borderRadius:10,marginTop:6}}>
            <Text style={styles.cardTitle}>Vehicle · {vehicle.registration_number || vehicle.category || vehicle.vehicle_id}</Text>
            {['rc','pollution','insurance','fitness','permit'].map(doc => <Text key={doc} style={styles.cardSub}>{doc.toUpperCase()}: {vehicle.documents?.[doc] || 'missing'}</Text>)}
          </View>)}
          <Text style={styles.cardSub}>Approved Vehicles: {item._approvalChecklist.approved_vehicles || 0} · Pending Vehicles: {item._approvalChecklist.pending_vehicles || 0}</Text>
          <Text style={styles.cardSub}>Driver द्वारा चुने और Save किए क्षेत्र: {item._approvalChecklist.assigned_service_areas || 0}</Text>
          {Number(item._approvalChecklist.admin_assigned_service_areas || 0) > 0 ? <Text style={styles.cardSub}>Admin द्वारा अनुमत अधिकतम क्षेत्र: {item._approvalChecklist.admin_assigned_service_areas}</Text> : null}
          {item._approvalChecklist.driver_review_note ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>पिछला Reject कारण: {item._approvalChecklist.driver_review_note}</Text> : null}
          {Object.entries(item._approvalChecklist.document_review_notes || {}).map(([doc,note]) => <Text key={doc} style={[styles.cardSub,{color:'#B3261E'}]}>{doc.toUpperCase()} कारण: {note}</Text>)}
          {(item._approvalChecklist.vehicle_review_notes || []).map(v => <Text key={v.vehicle_id} style={[styles.cardSub,{color:'#B3261E'}]}>Vehicle {v.category} ({v.registration_number}) कारण: {v.review_note}</Text>)}
          <Text style={styles.cardSub}>Approval के लिए व्यक्तिगत और हर वाहन के सभी जरूरी दस्तावेज़ों की नवीनतम वैध कॉपी तथा कम-से-कम एक Approved Vehicle जरूरी है। Service Area चयन Approval के लिए अनिवार्य नहीं है।</Text>
        </View> : item._kind === 'driver' && item._approvalChecklistError ? <Text style={styles.cardSub}>Approval checklist: {item._approvalChecklistError}</Text> : null}
        {item._kind === 'driver' && adminMenuAllowed('serviceAreas') ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardSub}>Admin द्वारा निर्धारित Service Areas (इनको Ride Matching में प्राथमिकता मिलेगी):</Text>
          {['अल्मोड़ा','बागेश्वर','चमोली','चंपावत','देहरादून','हरिद्वार','नैनीताल','पौड़ी गढ़वाल','पिथौरागढ़','रुद्रप्रयाग','टिहरी गढ़वाल','ऊधम सिंह नगर','उत्तरकाशी'].map(district => {
            const districtAreas = serviceAreaRows.filter(a => a.active && a.district === district);
            return <View key={district} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
              <Text style={styles.cardTitle}>{district} ({districtAreas.length})</Text>
              {districtAreas.length === 0 ? <Text style={styles.cardSub}>कोई Active locality नहीं</Text> : districtAreas.map(area => {
                const selected = (driverAreaSelections[item._id] || []).includes(area.id);
                return <TouchableOpacity key={area.id} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setDriverAreaSelections(old => ({ ...old, [item._id]: selected ? (old[item._id] || []).filter(id => id !== area.id) : [...(old[item._id] || []), area.id] }))}>
                  <Text style={styles.cardTitle}>{selected ? '☑' : '□'}  {area.locality}</Text>
                </TouchableOpacity>;
              })}
            </View>;
          })}
          <Text style={styles.cardSub}>कुल चुने गए Admin Service Areas: {(driverAreaSelections[item._id] || []).length}</Text>
          <Button title="Driver के Service Areas सेव करें" onPress={() => runBusy(async () => { await assignAdminDriverServiceAreas(item._id, driverAreaSelections[item._id] || []); const checklist = await getAdminDriverApprovalChecklist(item._id); setRoleItems(old => old.map(row => row._id === item._id ? { ...row, _approvalChecklist: checklist } : row)); Alert.alert('सफल','Driver के Service Areas अपडेट हो गए।'); })} />
        </View> : null}
        {item._kind === 'driver' || item._kind === 'hotel' ? <View style={styles.fieldWrap}>
          <Text style={styles.fieldLabel}>{item._kind === 'driver' ? 'Driver' : 'Hotel'} Reject करने का कारण (जरूरी)</Text>
          <TextInput style={styles.input} multiline maxLength={500} value={form[`${item._kind}_reject_${item._id}`] || ''} onChangeText={v => update(`${item._kind}_reject_${item._id}`,v)} placeholder={lang==='hi'?"कौन-सी जानकारी या दस्तावेज़ गलत है?":"Which details or documents need correction?"} />
        </View> : null}
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <Button title="Approve" onPress={() => runBusy(async () => {
            let trialStarted = null;
            if (item._kind === 'driver') {
              await setAdminDriverStatus(item._id, 'approved');
              try { await startAdminDriverSubscriptionTrial(item._id); trialStarted = true; }
              catch (trialError) { trialStarted = false; console.warn('Driver trial was not auto-started:', trialError?.message || trialError); }
            } else await setAdminHotelStatus(item._id, 'approved');
            setRoleItems(old => old.filter(x => x._id !== item._id));
            Alert.alert('Updated', item._kind === 'driver' ? (trialStarted ? 'Driver Approved. 30 दिन का one-time Subscription Trial शुरू हो गया।' : 'Driver Approved, लेकिन Trial शुरू नहीं हुआ। Owner Admin को Subscription Trial जाँचना होगा।') : 'Hotel Approval status update request sent.');
          })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => {
            if (item._kind === 'driver') {
              const note = String(form[`driver_reject_${item._id}`] || '').trim();
              if (!note) throw new Error('Driver Reject करने का कारण लिखें।');
              await setAdminDriverStatus(item._id, 'rejected', note);
            } else {
              const note = String(form[`hotel_reject_${item._id}`] || '').trim();
              if (!note) throw new Error('Hotel Reject करने का कारण लिखें।');
              await setAdminHotelStatus(item._id, 'rejected', note);
            }
            setRoleItems(old => old.filter(x => x._id !== item._id));
          })} />
        </View>
      </View>)}</>;
    }
    if (page === 'vehicleOwnerReviewList') {
      return <>{roleItems.length === 0 ? <Text style={styles.empty}>कोई Pending Vehicle Owner आवेदन नहीं है।</Text> : roleItems.map(item => <View key={item.user_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Text style={styles.cardTitle}>Vehicle Owner · {item.full_name}</Text>
        <Text style={styles.cardSub}>User ID: {item.user_id}</Text><Text style={styles.cardSub}>Mobile: {item.phone || '—'} · Status: {item.verification_status}</Text>
        {item.review_note ? <Text style={styles.cardSub}>पिछली टिप्पणी: {item.review_note}</Text> : null}
        <TextInput fieldTitle={lang==='hi'?"Reject का कारण":"Rejection reason"} style={styles.input} value={form['vehicle_owner_reject_'+item.user_id] || ''} onChangeText={v => update('vehicle_owner_reject_'+item.user_id,v)} placeholder={lang==='hi'?"जैसे: दस्तावेज़ अधूरे हैं":"E.g. Required documents are missing"} />
        <View style={{flexDirection:'row',gap:8}}>
          <Button title="Approve Owner" onPress={() => runBusy(async () => { await reviewAdminVehicleOwner(item.user_id,'approved'); setRoleItems(old => old.filter(x => x.user_id !== item.user_id)); })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { const note=String(form['vehicle_owner_reject_'+item.user_id] || '').trim(); if(note.length<5) throw new Error('Reject करने का कारण कम-से-कम 5 अक्षर लिखें।'); await reviewAdminVehicleOwner(item.user_id,'rejected',note); setRoleItems(old => old.filter(x => x.user_id !== item.user_id)); })} />
        </View>
      </View>)}</>;
    }
    if (page === 'seatLayoutsList') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Admin-approved Sharing Physical Seat Layout</Text>
        <Button title="वाहन सूची Refresh करें" color="#4267A5" onPress={() => runBusy(async () => setRoleItems(await getAdminVehiclesForSeatLayout() || []))} />
        <Text style={styles.cardSub}>केवल वाहन की वास्तविक passenger seats दर्ज करें। Driver seat शामिल न करें। RC में सत्यापित क्षमता से अधिक सीटें सेव नहीं होंगी; जरूरत हो तो RC capacity से कम passenger seats configure करें। Front +₹10, Middle +₹5, Rear +₹0 surcharge server पर लगेगा।</Text>
        {roleItems.length === 0 ? <Text style={styles.empty}>कोई Active, Approved और RC-capacity-verified वाहन नहीं मिला।</Text> : roleItems.map(item => {
          const key = `sharing_seat_layout_${item.vehicle_id}`;
          const current = form[key] ?? JSON.stringify(item.seat_layout || [], null, 2);
          return <View key={item.vehicle_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{item.category} · {item.registration_number}</Text>
            <Text style={styles.cardSub}>{item.vehicle_name || 'Vehicle'} · Passenger RC Capacity: {item.passenger_capacity} · Saved Seats: {(item.seat_layout || []).length}</Text>
            <Text style={styles.fieldLabel}>वास्तविक सीटों का JSON (seat_code, seat_zone, row_number, position_label)</Text>
            <TextInput style={[styles.input,{minHeight:150,textAlignVertical:'top'}]} multiline value={current} onChangeText={v => update(key,v)} autoCapitalize="none" placeholder={'[\n  {"seat_code":"<actual seat code>","seat_zone":"front|middle|rear","row_number":1,"position_label":"<actual position>"}\n]'} />
            <Button title="वास्तविक सीट लेआउट Approve + Save करें" onPress={() => runBusy(async () => {
              let seats;
              try { seats = JSON.parse(String(form[key] ?? current)); } catch { throw new Error('Seat layout JSON सही नहीं है।'); }
              if (!Array.isArray(seats)) throw new Error('Seat layout JSON array होना चाहिए।');
              const saved = await saveAdminVehicleSeatLayout(item.vehicle_id,seats);
              const rows = await getAdminVehiclesForSeatLayout(); setRoleItems(rows || []);
              setForm(old => { const next = {...old}; delete next[key]; return next; });
              Alert.alert('सफल',`${saved} वास्तविक passenger seats Admin द्वारा approve हुईं।`);
            })} />
          </View>;
        })}
      </>;
    }
    if (page === 'driverVehicleReviewList') {
      return <>{roleItems.length === 0 ? <Text style={styles.empty}>कोई Pending वाहन नहीं है।</Text> : roleItems.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Text style={styles.cardTitle}>{item.category} · {item.registration_number}</Text>
        <Text style={styles.cardSub}>Driver: {item.driver_id} · {item.company || ''} {item.model || item.make_model || ''} · Driver-entered seats: {item.seats} · {item.fuel_type || 'Fuel not set'} · {(item.facilities || []).join(', ')}</Text>
        <Button title="Driver की RC फोटो देखें (5 मिनट)" color="#4267A5" onPress={() => runBusy(async () => { const doc = await getAdminDriverRcDocumentUrl(item.driver_id,item.id); await Linking.openURL(doc.url); if (doc.review_status !== 'approved') Alert.alert('RC अभी Pending है','Capacity Verify करने से पहले Driver Documents में RC को Admin द्वारा Approve करना जरूरी है।'); })} />
        <View style={styles.fieldWrap}><Text style={styles.fieldLabel}>RC देखकर Passenger Capacity दर्ज करें (Driver की सीट शामिल न करें)</Text><TextInput style={styles.input} keyboardType="number-pad" value={form[`vehicle_rc_capacity_${item.id}`] ?? String(item.seats || '')} onChangeText={v => update(`vehicle_rc_capacity_${item.id}`,v.replace(/[^0-9]/g,''))} placeholder={lang==='hi'?"RC के अनुसार जैसे: 4":"E.g. 4, as shown on RC"} /></View>
        <Text style={styles.cardTitle}>Admin Fare Classification / किराया श्रेणी</Text>
        <Text style={styles.cardSub}>यह चयन केवल Admin करेगा। Driver को किराया दर या श्रेणी बदलने का अधिकार नहीं है।</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>{[['sadharan','साधारण'],['deluxe','Deluxe'],['luxury','Luxury'],['super_luxury','Super Luxury']].map(([v,l]) => <Button key={v} title={(form[`fare_class_${item.id}`] || item.rto_fare_category)===v ? `✓ ${l}` : l} color={(form[`fare_class_${item.id}`] || item.rto_fare_category)===v ? GREEN : '#173B8F'} onPress={() => setForm(old => ({...old,[`fare_class_${item.id}`]:v,...(['luxury','super_luxury'].includes(v)?{[`ac_type_${item.id}`]:'not_applicable'}:{})}))} />)}</View>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:6}}>{(['luxury','super_luxury'].includes(form[`fare_class_${item.id}`] || item.rto_fare_category) ? [['not_applicable','लागू नहीं']] : [['non_ac','Non-AC'],['ac','AC']]).map(([v,l]) => <Button key={v} title={(form[`ac_type_${item.id}`] || item.ac_type || 'non_ac')===v ? `✓ ${l}` : l} color={(form[`ac_type_${item.id}`] || item.ac_type || 'non_ac')===v ? GREEN : '#173B8F'} onPress={() => update(`ac_type_${item.id}`,v)} />)}</View>
        <Text style={styles.cardSub}>पहले Fare Classification सेव करें, फिर RC Capacity Verify + Approve करें।</Text>
        <Button title="Save Admin Fare Classification" onPress={() => runBusy(async () => { const cls=form[`fare_class_${item.id}`] || item.rto_fare_category; const ac=form[`ac_type_${item.id}`] || item.ac_type || 'non_ac'; if(!cls) throw new Error('RTO Fare श्रेणी चुनें।'); await setAdminVehicleFareClass(item.id,cls,ac); Alert.alert('Saved','Admin Fare Classification सेव हो गई।'); })} />
        <Text style={styles.cardSub}>Approve करने पर RC में सत्यापित क्षमता ही गाड़ी की अधिकतम Passenger Capacity बनेगी। RC दस्तावेज़ भी Approved होना जरूरी है।</Text>
        <View style={styles.fieldWrap}><Text style={styles.fieldLabel}>Vehicle Reject करने का कारण (जरूरी)</Text><TextInput style={styles.input} multiline maxLength={500} value={form[`vehicle_reject_${item.id}`] || ''} onChangeText={v => update(`vehicle_reject_${item.id}`,v)} placeholder={lang==='hi'?"जैसे: RC का नंबर मेल नहीं खाता":"E.g. RC number does not match"} /></View>
        <View style={{flexDirection:'row',gap:8}}>
          <Button title="RC Capacity Verify + Approve" onPress={() => runBusy(async () => { const cap = Number(form[`vehicle_rc_capacity_${item.id}`] ?? item.seats); if (!Number.isInteger(cap) || cap < 1) throw new Error('RC की Passenger Capacity दर्ज करें।'); await verifyAdminVehicleRcCapacity(item.id,cap); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { const note=String(form[`vehicle_reject_${item.id}`] || '').trim(); if(!note) throw new Error('Vehicle Reject करने का कारण लिखें।'); await reviewAdminDriverVehicle(item.id,'rejected',note); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
        </View>
      </View>)}</>;
    }
    if (page === 'driverDocumentReviewList') {
      return <>{roleItems.length === 0 ? <Text style={styles.empty}>कोई Pending ड्राइवर दस्तावेज़ नहीं है।</Text> : roleItems.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Text style={styles.cardTitle}>{DRIVER_DOCUMENT_LABELS[item.document_type] || item.document_type}</Text>
        <Text style={styles.cardSub}>Pending · {item.created_at ? new Date(item.created_at).toLocaleString() : ''}</Text>
        {item.vehicle_id ? <Text style={styles.cardSub}>संबंधित वाहन: {item.vehicle_registration_number || item.vehicle_category || item.vehicle_id}</Text> : (['rc','pollution','insurance','fitness','permit'].includes(item.document_type) ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>चेतावनी: पुराने वाहन दस्तावेज़ में Vehicle Mapping नहीं है; वाहन सत्यापित किए बिना Approve न करें।</Text> : <Text style={styles.cardSub}>Driver-level document</Text>)}
        {['license','pollution','insurance','fitness','permit'].includes(item.document_type) ? <Text style={[styles.cardSub,{color:!item.expires_at || item.expires_at < indiaDate() ? '#B3261E' : '#5D7180'}]}>Expiry: {item.expires_at || 'दर्ज नहीं'} </Text> : null}
        {documentApprovalBlock(item) ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>{documentApprovalBlock(item)}</Text> : null}
        {item.document_type === 'rc' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardSub}>OCR सुझाव / OCR suggestions (Admin verification जरूरी)</Text>
          <Text style={styles.cardSub}>Registration Number: {item.ocr_registration_number || 'नहीं पढ़ा गया'}</Text>
          <Text style={styles.cardSub}>Passenger Capacity: {item.ocr_passenger_capacity || 'नहीं पढ़ी गई'}</Text>
          {item.ocr_engine ? <Text style={styles.cardSub}>Source: {item.ocr_engine}</Text> : null}
          {item.ocr_text ? <Text style={styles.cardSub}>OCR Text: {String(item.ocr_text).slice(0,800)}</Text> : null}
          <Text style={styles.cardSub}>अंतिम approval Admin मूल RC देखकर करेगा।</Text>
        </View> : null}
        <Button title="दस्तावेज़ 5 मिनट के लिए खोलें" onPress={() => runBusy(async () => { const url = await getDriverDocumentSignedUrl(item.storage_path); await Linking.openURL(url); })} />
        <View style={styles.fieldWrap}><Text style={styles.fieldLabel}>दस्तावेज़ Reject करने का कारण (जरूरी)</Text><TextInput style={styles.input} multiline maxLength={500} value={form[`document_reject_${item.id}`] || ''} onChangeText={v => update(`document_reject_${item.id}`,v)} placeholder={lang==='hi'?"जैसे: फोटो अस्पष्ट या दस्तावेज़ में गलती":"E.g. Unclear photo or incorrect document"} /></View>
        <View style={{flexDirection:'row',gap:8}}>
          <Button title="Approve" disabled={!!documentApprovalBlock(item)} onPress={() => runBusy(async () => { const block = documentApprovalBlock(item); if (block) throw new Error(block); await reviewAdminDriverDocument(item.id,'approved'); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { const note=String(form[`document_reject_${item.id}`] || '').trim(); if(!note) throw new Error('दस्तावेज़ Reject करने का कारण लिखें।'); await reviewAdminDriverDocument(item.id,'rejected',note); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
        </View>
      </View>)}</>;
    }
    if (page === 'hotelPhotoReviewList' || page === 'hotelDocumentReviewList') {
      const isPhoto = page === 'hotelPhotoReviewList';
      const refreshHotelMedia = () => runBusy(async () => {
        const rows = isPhoto ? await getAdminPendingHotelImages() : await getAdminPendingHotelDocuments();
        setRoleItems(rows || []);
      });
      const reviewHotelMedia = (item, status) => runBusy(async () => {
        if (isPhoto) await setAdminHotelImageStatus(item.id, status);
        else await setAdminHotelDocumentStatus(item.id, status);
        const rows = isPhoto ? await getAdminPendingHotelImages() : await getAdminPendingHotelDocuments();
        setRoleItems(rows || []);
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{isPhoto ? 'Hotel Photo Review / होटल फोटो जाँच' : 'Hotel Document Review / होटल दस्तावेज़ जाँच'}</Text>
        <Text style={styles.cardSub}>केवल Pending {isPhoto ? 'फोटो' : 'दस्तावेज़'} यहाँ दिखते हैं। निजी मीडिया के Preview URL सीमित समय के लिए जारी होते हैं।</Text>
        <Button title={isPhoto ? 'Photo List Refresh करें' : 'Document List Refresh करें'} color="#4267A5" onPress={refreshHotelMedia} />
        {roleItems.length === 0 ? <Text style={styles.empty}>अभी कोई Pending {isPhoto ? 'फोटो' : 'दस्तावेज़'} नहीं है।</Text> : roleItems.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{hotelName(item.hotel_name,lang)} · {isPhoto?hotelImageType(item.image_type,lang):(lang==='hi'?'दस्तावेज़':'Document')}</Text>
          {isPhoto && item.preview_url ? <Image source={{ uri: item.preview_url }} style={{ width: '100%', height: 180, borderRadius: 10 }} resizeMode="cover" /> : null}
          {!item.preview_url ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>सुरक्षित Preview URL उपलब्ध नहीं है। Refresh करें या Storage access की जाँच करें।</Text> : null}
          <Text style={styles.cardSub}>{hotelSubtitle({approval_status:'pending',address:item.hotel_address},lang)}</Text>
          {!isPhoto && item.preview_url ? <Button title="दस्तावेज़ खोलें" onPress={() => Linking.openURL(item.preview_url).catch(() => Alert.alert('लिंक नहीं खुला', 'दस्तावेज़ URL उपलब्ध नहीं है।'))} /> : null}
          <View style={{ flexDirection: 'row', flexWrap:'wrap', gap: 8 }}>
            <Button title="Approve" onPress={() => reviewHotelMedia(item, 'approved')} />
            <Button title="Reject" color="#B3261E" onPress={() => reviewHotelMedia(item, 'rejected')} />
          </View>
        </View>)}
      </>;
    }
    if (page === 'routeFaresList') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Driver Routes / प्रकाशित गाड़ियों के रूट</Text>
        <Text style={styles.cardSub}>अब Driver Google Maps पर किसी भी गाँव, कस्बे, जिले या राज्य का Pickup और Destination चुनकर अपनी Trip प्रकाशित कर सकता है। नीचे Admin को सभी प्रकाशित Trips, समय, सीटें और किराया दिखाई देगा। Service Area सूची Driver के Outstation Route को सीमित नहीं करती।</Text>
        <Button title="Routes Refresh करें" onPress={() => runBusy(async () => setRoleItems(await getAdminPublishedDriverRoutes() || []))} />
        {roleItems.map((trip, index) => <View key={trip.trip_id || index} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{trip.pickup} → {trip.drop_location}</Text>
          <Text style={styles.cardSub}>Driver ID: {trip.driver_id} · Vehicle ID: {trip.vehicle_id}</Text>
          <Text style={styles.cardSub}>Departure: {trip.departure_at ? new Date(trip.departure_at).toLocaleString() : '—'}</Text>
          <Text style={styles.cardSub}>Seats: {trip.available_seats}/{trip.total_seats} खाली · कुल किराया: ₹{Number(trip.total_route_fare || 0).toFixed(0)} · प्रति सीट: ₹{Number(trip.fare_per_seat || 0).toFixed(0)}</Text>
          <Text style={styles.cardSub}>स्थिति: {trip.trip_status || '—'} · प्रकाशित: {trip.created_at ? new Date(trip.created_at).toLocaleString() : '—'}</Text>
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>अभी कोई Driver Trip प्रकाशित नहीं हुई है।</Text> : null}
      </>;
    }
    if (page === 'faresList' || page === 'bookingsList' || page === 'reportsList' || page === 'complaintsList' || page === 'usersList' || page === 'hotelOwnerBookings') {
      const fareCoverageCategories = ['sadharan_non_ac','sadharan_ac','deluxe_non_ac','deluxe_ac','luxury_non_ac','super_luxury_non_ac'];
      const fareCoverageRows = ['hilly','plain'].map(areaType => ({
        areaType,
        cells: fareCoverageCategories.map(category => {
          const matching = roleItems.filter(rule => String(rule.area_type).toLowerCase() === areaType && String(rule.vehicle_category).trim().toLowerCase() === category);
          return { category, active: matching.filter(rule => rule.active).length, total: matching.length };
        })
      }));
      const visibleRows = page === 'bookingsList'
        ? roleItems.filter(item => {
            const query = adminBookingSearch.trim().toLowerCase();
            const status = String(item.booking_status || item.status || '').toLowerCase();
            const matchesSearch = !query || [item.booking_id,item.id,item.customer_name,item.customer_phone,item.driver_name,item.driver_phone,item.pickup,item.drop_location,item.vehicle_category].some(value => String(value || '').toLowerCase().includes(query));
            return matchesSearch && (adminBookingStatusFilter === 'all' || status === adminBookingStatusFilter);
          })
        : page === 'usersList'
          ? roleItems.filter(item => adminCustomerStatusFilter === 'all' || String(item.account_status || 'active').toLowerCase() === adminCustomerStatusFilter)
          : roleItems;
      return <>{page === 'bookingsList' ? <>
        <View style={{ backgroundColor:ADMIN_SKY, borderRadius:16, borderBottomWidth:4, borderBottomColor:ADMIN_ORANGE, padding:15, marginBottom:12 }}>
          <Text style={{ color:'#FFFFFF', fontSize:19, fontWeight:'900' }}>🚕 Taxi Booking Monitor</Text>
          <Text style={{ color:'#EAF5FB', fontSize:12, marginTop:4 }}>सभी Taxi bookings की स्थिति, यात्री, Driver और Fare एक जगह देखें।</Text>
        </View>
        <View style={{ flexDirection:'row', flexWrap:'wrap', justifyContent:'space-between', marginBottom:5 }}>
          {[{label:'कुल बुकिंग',value:roleItems.length,color:ADMIN_DEEP},{label:'Pending',value:roleItems.filter(x=>['pending','requested'].includes(String(x.booking_status||x.status||'').toLowerCase())).length,color:'#9A5B00'},{label:'Active',value:roleItems.filter(x=>['accepted','driver_arriving','ongoing'].includes(String(x.booking_status||x.status||'').toLowerCase())).length,color:SUCCESS},{label:'Completed',value:roleItems.filter(x=>String(x.booking_status||x.status||'').toLowerCase()==='completed').length,color:ADMIN_DEEP}].map((stat,index)=><View key={stat.label} style={{ width:'48.5%', backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#DCE7EF', borderTopWidth:3, borderTopColor:index===1?ADMIN_ORANGE:ADMIN_SKY, borderRadius:13, padding:11, marginBottom:9 }}>
            <Text style={{ color:'#607D91', fontSize:11, fontWeight:'700' }}>{stat.label}</Text><Text style={{ color:stat.color, fontSize:22, fontWeight:'900', marginTop:3 }}>{stat.value}</Text>
          </View>)}
        </View>
        <View style={{ backgroundColor:'#F1F8FC', borderRadius:12, padding:11, marginBottom:10 }}>
          <Text style={{ color:ADMIN_DEEP, fontSize:12, fontWeight:'700' }}>Booking records: {roleItems.length} · नीचे प्रत्येक booking की पूरी जानकारी और उपलब्ध live monitoring देखें।</Text>
          <Text style={{ color:ADMIN_DEEP, fontSize:15, fontWeight:'900', marginBottom:8 }}>🔎 Booking खोजें और Filter करें</Text>
          <TextInput testID="dsafar-admin-booking-search" style={[styles.input,{backgroundColor:'#F9FCFE'}]} value={adminBookingSearch} onChangeText={setAdminBookingSearch} placeholder={lang==='hi'?"बुकिंग ID, नाम, मोबाइल या रूट खोजें":"Search booking ID, name, mobile or route"} placeholderTextColor={FORM_HINT_COLOR} accessibilityLabel="Search bookings by ID, customer, driver, phone or route" />
          <Text style={[styles.fieldLabel,{marginTop:8}]}>Booking Status / स्थिति</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
            {['all','pending','requested','accepted','driver_arriving','ongoing','completed','cancelled'].map(status => <TouchableOpacity key={status} accessibilityRole="button" onPress={() => setAdminBookingStatusFilter(status)} style={{paddingHorizontal:10,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:adminBookingStatusFilter===status?ADMIN_SKY:'#CBDCE8',backgroundColor:adminBookingStatusFilter===status?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:7}}><Text style={{fontSize:11,fontWeight:'800',color:adminBookingStatusFilter===status?ADMIN_DEEP:'#475569'}}>{adminBookingStatusFilter===status?'✓ ':''}{status==='all'?'सभी':status.replace(/_/g,' ')}</Text></TouchableOpacity>)}
          </View>
          <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginTop:4}}>
            <Text style={{color:ADMIN_DEEP,fontSize:13,fontWeight:'900'}}>दिख रहे परिणाम: {visibleRows.length} / {roleItems.length}</Text>
            <Button title="↻ Bookings Refresh करें" color={ADMIN_SKY} onPress={() => loadAdminSection('bookings')} />
          </View>
        </View>
      </> : null}{page === 'usersList' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Text style={styles.cardTitle}>Customer Search / ग्राहक खोजें</Text>
        <TextInput style={styles.input} value={form.adminCustomerSearch || ''} onChangeText={value => setForm(old => ({ ...old, adminCustomerSearch: value }))} placeholder={lang==='hi'?"ग्राहक का नाम, मोबाइल या User ID":"Customer name, mobile or user ID"} placeholderTextColor={FORM_HINT_COLOR} />
        <Button title="Search Customers" onPress={() => runBusy(async () => setRoleItems(await getAdminProfiles(form.adminCustomerSearch || '') || []))} />
        <Button title="Refresh Customer List" color="#173B8F" onPress={() => runBusy(async () => setRoleItems(await getAdminProfiles(form.adminCustomerSearch || '') || []))} />
        <Text style={[styles.fieldLabel,{marginTop:8}]}>Account Status / खाता स्थिति</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',marginTop:6}}>
          {['all','active','blocked','suspended'].map(status => <TouchableOpacity key={status} accessibilityRole="button" onPress={() => setAdminCustomerStatusFilter(status)} style={{paddingHorizontal:11,paddingVertical:8,borderRadius:18,borderWidth:1,borderColor:adminCustomerStatusFilter===status?ADMIN_SKY:'#CBDCE8',backgroundColor:adminCustomerStatusFilter===status?'#EAF5FB':'#FFFFFF',marginRight:6,marginBottom:7}}><Text style={{fontSize:12,fontWeight:'800',color:adminCustomerStatusFilter===status?ADMIN_DEEP:'#475569'}}>{adminCustomerStatusFilter===status?'✓ ':''}{status==='all'?'सभी':status}</Text></TouchableOpacity>)}
        </View>
        <Text style={styles.cardSub}>सूची केवल Customer role वाले accounts दिखाती है। Account Block/Unblock केवल Owner कर सकता है।</Text>
      </View> : null}{page === 'faresList' && <>{['sharing','personal'].map(mode=><View key={mode} style={styles.record}>
        <Text style={styles.cardTitle}>{mode==='sharing'?'Sharing':'Personal'} · Master Fare (₹/km)</Text>
        <Text style={styles.cardSub}>{lang==='hi'?'मैदानी / पहाड़ी · अलग प्रकाशित दरें। GST का हिस्सा CA से सत्यापित होना बाकी है।':'Plain / Hill · separate published rates. Tax allocation awaits confirmed treatment.'}</Text>
        {MODE_FARE_VEHICLES.map(([key,name])=>{const k=mode+'_'+key;const plain=roleItems.find(r=>r.active&&r.vehicle_category===k&&r.area_type==='plain');const hill=roleItems.find(r=>r.active&&r.vehicle_category===k&&r.area_type==='hilly');return <View key={k} style={{paddingVertical:7,borderBottomWidth:1,borderBottomColor:'#E3EBF1'}}><Text style={styles.cardTitle}>{name}</Text><Text style={styles.cardSub}>Plain ₹{plain?.per_km??'—'} / Hill ₹{hill?.per_km??'—'}</Text>{[plain,hill].filter(Boolean).map(r=><Button key={r.id} compact title={(r.area_type==='plain'?'Edit Plain':'Edit Hill')+' · '+(Number(r.discount_percent)||0)+'% discount'} onPress={()=>{go('fares',{...r,base_fare:String(r.base_fare),minimum_fare:String(r.minimum_fare),per_km:String(r.per_km),waiting_rate:String(r.waiting_rate),night_rate:String(r.night_rate),night_surcharge_percent:String(r.night_surcharge_percent||0),included_km:String(r.included_km||0),included_fare:String(r.included_fare||0),discount_percent:String(r.discount_percent||0),personal_booking_charge:String(r.personal_booking_charge||0)});}}/> )}</View>})}
      </View>)}{role==='admin'&&adminAccess?.admin_level==='owner'?<View style={styles.record}>
        <Text style={styles.cardTitle}>प्रस्तावित यात्री बीमा / Proposed passenger insurance</Text>
        <Text style={styles.cardSub}>बीमाकर्ता की वास्तविक पुष्टि तक पॉलिसी सक्रिय नहीं है और प्रीमियम नहीं लिया जाएगा।</Text>
        <TextInput fieldTitle="प्रति नामित यात्री प्रस्तावित कवर (₹)" style={styles.input} value={insuranceTargetDraft} onChangeText={setInsuranceTargetDraft} keyboardType="number-pad" placeholder="500000" placeholderTextColor={FORM_HINT_COLOR}/>
        <Button title="प्रस्तावित कवर सेव करें" disabled={!launchCommerceSettings} onPress={()=>runBusy(async()=>{const amount=await updatePassengerInsuranceTarget(insuranceTargetDraft);setInsuranceTargetDraft(String(amount));setLaunchCommerceSettings(old=>({...old,insurance_target_inr:amount}));Alert.alert('सेव हुआ','यह केवल प्रस्तावित कवर है; कोई पॉलिसी जारी नहीं हुई।');})}/>
      </View>:null}<View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>Fare Setup स्थिति</Text><Text style={styles.cardSub}>कुल नियम: {roleItems.length} · Active: {roleItems.filter(rule => rule.active).length} · Inactive: {roleItems.filter(rule => !rule.active).length}</Text><Text style={styles.cardSub}>नया Taxi Fare Quote तभी बनेगा जब संबंधित Hilly/Plain और Vehicle Category का Active Rule उपलब्ध होगा।</Text>{roleItems.filter(rule => rule.active).length === 0 ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>अभी कोई Active Fare Rule नहीं है — Taxi Booking Fare Quote के लिए Admin Setup जरूरी है।</Text> : null}</View><View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>Fare Coverage Matrix / किराया कवरेज</Text><Text style={styles.cardSub}>हर Terrain और Vehicle Category का Active Rule यहाँ दिखेगा। Auto का उपयोग केवल उन Local क्षेत्रों में होगा जहाँ Admin ने Auto चालू किया है।</Text>{fareCoverageRows.map(row => <View key={row.areaType} style={{marginTop:8}}><Text style={styles.cardTitle}>{row.areaType === 'hilly' ? 'Hilly / पहाड़ी' : 'Plain / मैदानी'}</Text>{row.cells.map(cell => <View key={`${row.areaType}-${cell.category}`} style={{flexDirection:'row',justifyContent:'space-between',paddingVertical:5,borderBottomWidth:0.5,borderBottomColor:'#DDDDDD'}}><Text style={styles.cardSub}>{{sadharan_non_ac:'साधारण Non-AC',sadharan_ac:'साधारण AC',deluxe_non_ac:'Deluxe Non-AC',deluxe_ac:'Deluxe AC',luxury_non_ac:'Luxury',super_luxury_non_ac:'Super Luxury'}[cell.category] || cell.category}</Text><Text style={[styles.cardSub,{fontWeight:'700',color:cell.active ? SUCCESS : '#B3261E'}]}>{cell.active ? `Active (${cell.active})` : cell.total ? `Inactive (${cell.total})` : 'Missing'}</Text></View>)}</View>)}<Text style={styles.cardSub}>Coverage: {fareCoverageRows.reduce((sum,row) => sum + row.cells.filter(cell => cell.active > 0).length,0)} / 12 संयोजन Active हैं।</Text><Button title="Fare Coverage Refresh करें" onPress={() => runBusy(async () => { setRoleItems(await getAdminFareRules() || []); })} /></View><Button title="नया Fare Rule जोड़ें" onPress={() => { go('fares',{ area_type:'hilly', vehicle_category:'sadharan_non_ac', base_fare:'0', minimum_fare:'0', per_km:'18', waiting_rate:'0', night_rate:'0', included_km:'0', included_fare:'0', discount_percent:'0', active_from:new Date().toISOString(), active:true }); }} /><Text style={styles.cardSub}>पुरानी RTO / Local संदर्भ दरें: साधारण Non-AC 16/18, साधारण AC 18/20, Deluxe Non-AC 20/22, Deluxe AC 22/25, Luxury 25/27, Super Luxury 35/40 (मैदानी/पहाड़ी ₹ प्रति KM)। Admin यहाँ हर दर Edit कर सकता है। ड्राइवर अपना किराया तय नहीं करता।</Text></>}
      {visibleRows.map((item, i) => <View key={item.booking_id || item.id || item.group_id || i} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        {page === 'faresList' ? <><Text style={styles.cardTitle}>{item.area_type === 'hilly' ? 'पहाड़ी' : 'मैदानी'} · {item.vehicle_category || '—'}</Text><Text style={styles.cardSub}>Base ₹{item.base_fare} · Minimum ₹{item.minimum_fare ?? 0} · प्रति KM ₹{item.per_km} · Waiting ₹{item.waiting_rate} · Night ₹{item.night_rate} · Discount {Number(item.discount_percent || 0)}%</Text><Text style={styles.cardSub}>स्थिति: {item.active ? 'Active' : 'Inactive'} · लागू तारीख: {item.active_from ? new Date(item.active_from).toLocaleString() : '—'}</Text><Button title="Edit Fare Rule" onPress={() => { go('fares',{ id:item.id, area_type:item.area_type, vehicle_category:item.vehicle_category, base_fare:String(item.base_fare ?? ''), minimum_fare:String(item.minimum_fare ?? 0), per_km:String(item.per_km ?? ''), waiting_rate:String(item.waiting_rate ?? 0), night_rate:String(item.night_rate ?? 0), included_km:String(item.included_km ?? 0), included_fare:String(item.included_fare ?? 0), discount_percent:String(item.discount_percent ?? 0), active_from:item.active_from || new Date().toISOString(), active:!!item.active, night_surcharge_percent:String(item.night_surcharge_percent||0), personal_booking_charge:String(item.personal_booking_charge||0) }); }} /><Button title={item.active ? 'Deactivate Rule' : 'Activate Rule'} color={item.active ? '#B3261E' : GREEN} onPress={() => runBusy(async () => { await createAdminFareRule({ ...item, active:!item.active }); setRoleItems(await getAdminFareRules() || []); })} /></> : <><Text style={styles.cardTitle}>{page === 'bookingsList' ? `${item.booking_type || 'Taxi'} · ${item.booking_status || item.status || ''}` : item.title || item.subject || item.full_name || item.booking_type || item.booking_status || item.status || item.vehicle_category || 'Record'}</Text>
        <Text style={styles.cardSub}>{item.pickup ? `${item.pickup} → ${item.drop_location || ''}` : item.description || item.phone || item.hotel_id || item.area_type || item.id}</Text></>}
        {page === 'usersList' ? <>
          <Text style={styles.cardSub}>User ID: {item.id || '—'}</Text>
          <Text style={styles.cardSub}>मोबाइल: {item.phone || 'उपलब्ध नहीं'} · Account Status: {item.account_status || '—'}</Text>
          <Text style={styles.cardSub}>खाता बना: {item.created_at ? new Date(item.created_at).toLocaleString() : '—'}</Text>
          <Text style={styles.cardSub}>Taxi: {item.taxi_booking_count ?? 0} · Sharing: {item.sharing_booking_count ?? 0} · Hotel: {item.hotel_booking_count ?? 0}</Text>
          <Text style={styles.cardSub}>Parcel: {item.parcel_booking_count ?? 0} · Tour: {item.tour_booking_count ?? 0} · Char Dham: {item.char_dham_booking_count ?? 0}</Text>
          {adminAccess?.admin_level === 'owner' ? <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8, marginTop:8 }}>
            {item.account_status === 'active' ? <Button title="Block Customer" color="#B3261E" onPress={() => Alert.alert('Customer Block करें?', 'इस account से नई Taxi, Sharing, Hotel, Parcel, Tour और Char Dham booking रोक दी जाएगी।', [{ text:'Cancel', style:'cancel' }, { text:'Block', style:'destructive', onPress:() => runBusy(async () => { await setAdminCustomerAccountStatus(item.id, 'blocked'); setRoleItems(await getAdminProfiles(form.adminCustomerSearch || '') || []); }) }])} /> : <Button title="Unblock / Activate" color={GREEN} onPress={() => Alert.alert('Customer Activate करें?', 'इस account को फिर से active किया जाएगा।', [{ text:'Cancel', style:'cancel' }, { text:'Activate', onPress:() => runBusy(async () => { await setAdminCustomerAccountStatus(item.id, 'active'); setRoleItems(await getAdminProfiles(form.adminCustomerSearch || '') || []); }) }])} />}
            {item.account_status !== 'suspended' ? <Button title="Suspend" color="#8A5A00" onPress={() => Alert.alert('Customer Suspend करें?', 'इस account से नई booking रोक दी जाएगी।', [{ text:'Cancel', style:'cancel' }, { text:'Suspend', style:'destructive', onPress:() => runBusy(async () => { await setAdminCustomerAccountStatus(item.id, 'suspended'); setRoleItems(await getAdminProfiles(form.adminCustomerSearch || '') || []); }) }])} /> : null}
          </View> : null}
        </> : <Text style={styles.cardSub}>{item.created_at || item.scheduled_at || ''}</Text>}
        {page === 'complaintsList' ? <>
          <Text style={styles.cardSub}>शिकायत: {item.description || 'विवरण उपलब्ध नहीं'} </Text>
          <Text style={styles.cardSub}>शिकायत की स्थिति: {item.status || 'pending'} · शिकायतकर्ता: {item.submitted_by || '—'}</Text>
          <Text style={styles.cardSub}>संबंधित Booking: {item.related_booking_id || '—'} · Assigned Admin: {item.assigned_to || 'अभी निर्धारित नहीं'}</Text>
          {['pending','in_progress','resolved','rejected','closed'].map(status => <Button key={status} title={status === 'pending' ? 'Pending' : status === 'in_progress' ? 'काम जारी' : status === 'resolved' ? 'समाधान हुआ' : status === 'rejected' ? 'अस्वीकृत' : 'बंद करें'} color={item.status === status ? GREEN : '#173B8F'} onPress={() => runBusy(async () => { await updateAdminComplaintStatus(item.id, status); setRoleItems(await getAdminComplaints() || []); })} />)}
        </> : null}
        {page === 'bookingsList' ? <>
          <View style={{ backgroundColor:'#EAF5FB', borderRadius:11, padding:10, marginTop:4, marginBottom:7 }}>
            <Text style={{ color:ADMIN_DEEP, fontSize:11, fontWeight:'800' }}>BOOKING REFERENCE</Text>
            <Text style={{ color:ADMIN_DEEP, fontSize:14, fontWeight:'900', marginTop:3 }}>{item.booking_id || item.id || '—'}</Text>
            <Text style={{ color:'#456477', fontSize:12, marginTop:4 }}>🚘 {item.vehicle_category || 'Vehicle not specified'} · {item.booking_type || 'Taxi'} · {item.booking_status || item.status || '—'}</Text>
          </View>
          <Text style={[styles.cardSub,{fontWeight:'800',color:ADMIN_DEEP}]}>👤 CUSTOMER</Text>
          <Text style={styles.cardSub}>{item.customer_name || '—'} · {item.customer_phone || 'फोन उपलब्ध नहीं'}</Text>
          <Text style={[styles.cardSub,{fontWeight:'800',color:ADMIN_DEEP,marginTop:5}]}>🚕 DRIVER & VEHICLE</Text>
          <Text style={styles.cardSub}>{item.driver_name || 'अभी आवंटित नहीं'} · {item.driver_phone || '—'}</Text>
          <Text style={styles.cardSub}>Verification: {item.driver_verification_status || '—'} · Online: {item.driver_online ? 'Yes' : 'No'}</Text>
          <Text style={styles.cardSub}>Vehicle: {item.vehicle_model || '—'} · {item.vehicle_registration || '—'}</Text>
          <View style={{ backgroundColor:'#FFF6ED', borderRadius:10, padding:10, marginTop:7 }}>
            <Text style={{ color:'#8A4B12', fontSize:11, fontWeight:'800' }}>FARE & PICKUP</Text>
            <Text style={{ color:ADMIN_DEEP, fontSize:13, fontWeight:'800', marginTop:3 }}>Fare: ₹{item.fare_quote ?? '—'} · Final: ₹{item.final_fare ?? '—'}</Text>
            <Text style={{ color:'#6B5A4B', fontSize:11, marginTop:3 }}>Pickup Area: {item.pickup_locality || '—'}</Text>
          </View>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8, marginTop: 8 }}>
            {item.customer_phone ? <Button title="Customer Call" onPress={() => Linking.openURL(`tel:${item.customer_phone}`)} /> : null}
            {item.driver_phone ? <Button title="Driver Call" onPress={() => Linking.openURL(`tel:${item.driver_phone}`)} /> : null}
          </View>
          {['accepted','driver_arriving','ongoing'].includes(item.booking_status) && item.driver_id ? <Button title={adminLiveLocationBookingId === item.booking_id ? 'Live Location Refreshing (15 sec)' : 'Driver Live Location देखें'} onPress={() => { setAdminLiveLocationBookingId(item.booking_id); setAdminLiveLocation(null); setAdminLiveLocationError(''); }} /> : null}
          {adminLiveLocationBookingId === item.booking_id ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>Admin Live Monitoring · {adminLiveLocation?.booking_status || item.booking_status}</Text>
            {adminLiveLocationError ? <Text style={styles.cardSub}>{adminLiveLocationError}</Text> : adminLiveLocation?.latitude != null ? <><Text style={styles.cardSub}>Driver: {adminLiveLocation.driver_name || item.driver_name || '—'}</Text><Text style={styles.cardSub}>Latitude: {adminLiveLocation.latitude} · Longitude: {adminLiveLocation.longitude}</Text><Text style={styles.cardSub}>Accuracy: {adminLiveLocation.accuracy_meters == null ? '—' : `${Math.round(adminLiveLocation.accuracy_meters)} m`} · Updated: {adminLiveLocation.updated_at ? new Date(adminLiveLocation.updated_at).toLocaleString() : '—'}</Text>
              <MapView
                provider={PROVIDER_GOOGLE}
                style={{ width:'100%', height:220, borderRadius:12, marginTop:10, marginBottom:8 }}
                region={{ latitude:Number(adminLiveLocation.latitude), longitude:Number(adminLiveLocation.longitude), latitudeDelta:0.012, longitudeDelta:0.012 }}
                loadingEnabled
                showsUserLocation={false}
                showsMyLocationButton={false}
              >
                <Marker coordinate={{ latitude:Number(adminLiveLocation.latitude), longitude:Number(adminLiveLocation.longitude) }} title={adminLiveLocation.driver_name || item.driver_name || 'Driver'} description={item.booking_id} />
              </MapView>
              <Text style={styles.cardSub}>{adminLiveLocation.is_stale ? '⚠️ Location 2 मिनट से पुरानी है' : 'Location ताज़ा है'}</Text><Button title="Google Maps में खोलें" onPress={() => Linking.openURL(`https://www.google.com/maps/search/?api=1&query=${adminLiveLocation.latitude},${adminLiveLocation.longitude}`)} /></> : <Text style={styles.cardSub}>Driver ने अभी Location Share नहीं की है या Location उपलब्ध नहीं है।</Text>}
            <Button title="Monitoring बंद" color="#777" onPress={() => { setAdminLiveLocationBookingId(null); setAdminLiveLocation(null); setAdminLiveLocationError(''); }} />
          </View> : null}
        </> : null}
        {page === 'hotelOwnerBookings' ? <><Text style={styles.cardSub}>Booking: {item.booking_status || '—'} · Payment: {item.payment_status || '—'} · Method: {item.payment_method || '—'}</Text>
        {item.booking_status === 'confirmed' && item.check_in === indiaDate() ? <>
          <Text style={styles.cardSub}>Customer से 6 अंकों का Check-in OTP लें और यहाँ दर्ज करके सत्यापित करें। OTP केवल आज की Check-in तारीख पर मान्य है।</Text>
          <TextInput fieldTitle={lang==='hi'?"चेक-इन OTP":"Check-in OTP"} style={styles.input} keyboardType="number-pad" maxLength={6} placeholder={lang==='hi'?"ग्राहक के 6 अंकों का चेक-इन OTP":"Customer’s 6-digit check-in OTP"} value={form[`hotel_checkin_owner_otp_${item.id}`]||''} onChangeText={v=>update(`hotel_checkin_owner_otp_${item.id}`,v.replace(/\\D/g,'').slice(0,6))}/>
          <Button title="Check-in OTP सत्यापित करें" color={ORANGE} onPress={()=>runBusy(async()=>{await verifyHotelCheckinOtp(item.id,form[`hotel_checkin_owner_otp_${item.id}`]);setForm(old=>({...old,[`hotel_checkin_owner_verified_${item.id}`]:true,[`hotel_checkin_owner_otp_${item.id}`] : ''}));Alert.alert('Check-in सत्यापित','Customer का OTP सही है। Check-in सत्यापन Audit Log में दर्ज हो गया है।');})}/>
          {form[`hotel_checkin_owner_verified_${item.id}`] ? <Text style={[styles.cardSub,{color:SUCCESS}]}>✓ Check-in OTP सत्यापित</Text> : null}
        </> : null}
        {['pending','confirmed'].includes(item.booking_status) ? <Button title="Customer से In-App Chat" onPress={() => runBusy(async()=>{ const thread=await getOrCreateHotelBookingChat(item.id); const threadId=typeof thread==='string'?thread:(thread?.id||thread?.thread_id); if(!threadId) throw new Error('Chat thread ID प्राप्त नहीं हुई।'); const auth=await supabase.auth.getUser(); setHotelBookingChatSenderId(auth.data?.user?.id||null); setHotelBookingChatThreadId(threadId); setChatMessages(await getHotelBookingChatMessages(threadId)||[]); hotelBookingChatUnsub.current?.(); hotelBookingChatUnsub.current=await subscribeToHotelBookingChat(threadId,message=>setChatMessages(old=>old.some(x=>x.id===message.id)?old:[...old,message])); go('hotelBookingChat'); })}/> : null}{item.booking_status === 'pending' && ((item.payment_method === 'pay_at_hotel' && item.payment_status === 'pending') || (item.payment_method === 'online' && item.payment_status === 'paid')) ? <View style={{ flexDirection: 'row', gap: 8 }}>
          <Button title="Confirm" onPress={() => runBusy(async () => { await confirmHotelOwnerBooking(item.id); const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); })} />
          {item.payment_method === 'pay_at_hotel' && item.payment_status === 'pending' ? <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { await rejectHotelOwnerBooking(item.id); const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); })} /> : null}
        </View> : item.booking_status === 'pending' && item.payment_method === 'online' && item.payment_status !== 'paid' ? <Text style={styles.cardSub}>Online payment confirmation का इंतज़ार है। Payment verified होने पर ही booking confirm की जा सकती है।</Text> : null}</> : null}
      </View>)}
      {page === 'usersList' && roleItems.length === 0 ? <Text style={styles.empty}>अभी Profiles सूची में कोई रिकॉर्ड नहीं है। Refresh करके दोबारा जाँचें।</Text> : null}
      {page === 'usersList' && roleItems.length > 0 && !visibleRows.length ? <Text style={styles.empty}>इस Account Status Filter में कोई Customer नहीं मिला।</Text> : null}
      {page === 'bookingsList' && roleItems.length > 0 && !visibleRows.length ? <Text style={styles.empty}>इस Search और Status Filter में कोई Booking नहीं मिली।</Text> : null}
      </>;
    }
    if (page === 'serviceAreasDriver') {
      if (!driverProfile) return <><Text style={styles.cardSub}>पहले Driver Registration पूरा करें।</Text><Button title="Driver Registration" onPress={() => go('register')} /></>;
      const uttarakhandDistricts = ['अल्मोड़ा','बागेश्वर','चमोली','चंपावत','देहरादून','हरिद्वार','नैनीताल','पौड़ी गढ़वाल','पिथौरागढ़','रुद्रप्रयाग','टिहरी गढ़वाल','ऊधम सिंह नगर','उत्तरकाशी'];
      const normalizedDriverAreaSearch = driverAreaSearch.trim().toLocaleLowerCase('hi');
      const allAvailableDriverAreaIds = driverAreaRows.map(area => area.id);
      const allAvailableAreasSelected = allAvailableDriverAreaIds.length > 0 && allAvailableDriverAreaIds.every(id => selectedDriverAreaIds.includes(id));
      const driverAreaGroups = uttarakhandDistricts.map(district => ({
        district,
        areas: driverAreaRows.filter(area => area.district === district && (!normalizedDriverAreaSearch || `${area.district} ${area.locality}`.toLocaleLowerCase('hi').includes(normalizedDriverAreaSearch)))
      })).filter(group => !normalizedDriverAreaSearch || group.areas.length > 0 || group.district.toLocaleLowerCase('hi').includes(normalizedDriverAreaSearch));
      return <>
        <Text style={styles.cardSub}>यह चयन Local Taxi और Sharing Trip के Pickup क्षेत्र की पात्रता तय करेगा। आप उत्तराखंड के सभी उपलब्ध Active क्षेत्रों या एक/अधिक जिलों के सभी Active क्षेत्रों को चुन सकते हैं। Outstation Personal Taxi पर यह क्षेत्र whitelist लागू नहीं होगी।</Text>
        <Text style={styles.cardSub}>Driver Approval के लिए Service Area अनिवार्य नहीं है। Approval के लिए पाँचों latest Approved Documents (Licence, RC, Pollution, Insurance, Live Photo) और कम-से-कम एक Approved Vehicle जरूरी हैं।</Text>
        <TextInput style={styles.input} value={driverAreaSearch} onChangeText={setDriverAreaSearch} placeholder={lang==='hi'?"जैसे: देहरादून या उत्तरकाशी":"E.g. Dehradun or Uttarkashi"} placeholderTextColor={FORM_HINT_COLOR} />
        <Text style={styles.cardSub}>चुने गए क्षेत्र: {selectedDriverAreaIds.length} · उत्तराखंड के 13 जिलों में उपलब्ध Active क्षेत्र</Text>
        <Button title={allAvailableAreasSelected ? 'सभी Active क्षेत्र हटाएँ' : 'All Uttarakhand · सभी उपलब्ध Active क्षेत्र चुनें'} color={allAvailableAreasSelected ? '#B3261E' : GREEN} onPress={() => setSelectedDriverAreaIds(old => allAvailableAreasSelected ? old.filter(id => !allAvailableDriverAreaIds.includes(id)) : [...new Set([...old,...allAvailableDriverAreaIds])])} />
        {driverAreaGroups.map(group => <View key={group.district} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{group.district} ({group.areas.length})</Text>
          {driverAreaRows.some(area => area.district === group.district) ? <Button title={driverAreaRows.filter(area => area.district === group.district).every(area => selectedDriverAreaIds.includes(area.id)) ? 'इस जिले का चयन हटाएँ' : 'इस जिले के सभी Active क्षेत्र चुनें'} color="#4267A5" onPress={() => setSelectedDriverAreaIds(old => { const ids=driverAreaRows.filter(area => area.district === group.district).map(area => area.id); const all=ids.length>0 && ids.every(id => old.includes(id)); return all ? old.filter(id => !ids.includes(id)) : [...new Set([...old,...ids])]; })} /> : null}
          {group.areas.length === 0 ? <Text style={styles.cardSub}>इस जिले में अभी कोई Active locality उपलब्ध नहीं है। Devbhoomi Safar सहायता केंद्र से संपर्क करें।</Text> : group.areas.map(area => {
            const checked = selectedDriverAreaIds.includes(area.id);
            return <TouchableOpacity key={area.id} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setSelectedDriverAreaIds(old => checked ? old.filter(id => id !== area.id) : [...old, area.id])}>
              <Text style={styles.cardTitle}>{checked ? '☑' : '□'}  {area.locality}</Text>
              <Text style={styles.cardSub}>Terrain: {area.area_type || 'Devbhoomi Safar की पुष्टि बाकी'} · Auto: {area.local_auto_enabled ? 'चालू' : 'बंद'}</Text>
            </TouchableOpacity>;
          })}
        </View>)}
        <Button title="मेरे Service Areas सेव करें" onPress={() => runBusy(async () => { await setMyDriverServiceAreas(selectedDriverAreaIds); const profile = await getMyDriverProfile(); setDriverProfile(profile); Alert.alert('सफल','आपके Service Areas सेव हो गए।'); })} />
        <Button title="खोज साफ करें" color="#777" onPress={() => setDriverAreaSearch('')} />
      </>;
    }
    if (page === 'adminReplacementDrivers') {
      return <>
        <Text style={styles.sectionTitle}>Replacement Driver Requests</Text>
        <Text style={styles.cardSub}>Insurance conditions, replacement driver documents और vehicle owner consent verify करने के बाद ही मंजूरी दें।</Text>
        <Button title="Refresh Requests" onPress={() => runBusy(async () => setAdminReplacementChanges(await getAdminVehicleDriverChangeRequests() || []))} />
        {adminReplacementChanges.map(item => <View key={item.request_id} style={styles.record}>
          <Text style={styles.cardTitle}>{item.registration_number || item.vehicle_id}</Text>
          <Text style={styles.cardSub}>{item.replacement_driver_name || item.replacement_driver_id} · {item.replacement_driver_phone || ''}</Text>
          <Text style={styles.cardSub}>{item.absence_reason} · {item.request_status}</Text>
          <Text style={styles.cardSub}>{new Date(item.starts_at).toLocaleString()} – {new Date(item.ends_at).toLocaleString()}</Text>
          {item.request_status === 'pending_admin' ? <Button title="Insurance verify करके Approve" onPress={() => Alert.alert('Insurance Verification','क्या आपने insurance policy की validity और authorized/replacement driver की शर्तें verify की हैं?', [{text:'Cancel',style:'cancel'},{text:'Verified & Approve',onPress:() => runBusy(async () => { await reviewAdminVehicleReplacement(item.request_id,'approved',true); setAdminReplacementChanges(await getAdminVehicleDriverChangeRequests() || []); })}])} /> : null}
          {item.request_status === 'pending_admin' ? <Button title="Reject Request" color="#B3261E" onPress={() => runBusy(async () => { await reviewAdminVehicleReplacement(item.request_id,'rejected',false,'Admin review rejected'); setAdminReplacementChanges(await getAdminVehicleDriverChangeRequests() || []); })} /> : null}
        </View>)}
        {!adminReplacementChanges.length ? <Text style={styles.empty}>Requests देखने के लिए Refresh दबाएँ।</Text> : null}
      </>;
    }

    if (page === 'driverVehicles') {
      const checklist = getDriverDocumentChecklist(driverDocumentRows, ownedVehicles);
      const docStatus = {missing:'जमा करना बाकी',pending:'Devbhoomi Safar की जाँच बाकी',approved:'स्वीकृत',rejected:'नई कॉपी दें',expired:'समाप्ति तारीख जाँचें'};
      const serviceAreaCount = (driverProfile?.service_areas?.length || 0);
      const adminAreaLimit = driverProfile?.admin_service_areas?.length || 0;
      const approvedVehicles = ownedVehicles.filter(v => v.active && v.verification_status === 'approved').length;
      return <>
        {driverProfile ? <View style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Driver Approval Checklist</Text>
          <Text style={styles.cardSub}>Profile: {driverProfile.verification_status || 'pending'} · {driverProfile.online ? 'Online' : 'Offline'}</Text>
          {driverProfile.review_note ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>Devbhoomi Safar की ओर से कारण: {publicBrandMessage(driverProfile.review_note)}</Text> : null}
          <Text style={styles.cardSub}>आपके चुने हुए Service Areas: {serviceAreaCount ? serviceAreaCount : 'अभी नहीं चुने'}</Text>
          {adminAreaLimit > 0 ? <Text style={styles.cardSub}>Devbhoomi Safar द्वारा तय अधिकतम क्षेत्र सीमा: {adminAreaLimit} · Ride इन्हीं चुने हुए क्षेत्रों में मिलेगी।</Text> : null}
          <Text style={styles.cardSub}>दस्तावेज़ स्वीकृत: {checklist.approved}/{checklist.total}</Text>
          <Text style={styles.cardTitle}>व्यक्तिगत दस्तावेज़</Text>
          {checklist.personal.map(doc => <Text key={doc.type} style={[styles.cardSub,{color:doc.status==='approved'?GREEN:'#B26A20'}]}>{doc.label}: {docStatus[doc.status] || doc.status}</Text>)}
          {checklist.byVehicle.map(group => <View key={group.vehicle.id} style={{padding:10,marginTop:8,borderWidth:1,borderColor:'#DCE7EF',borderRadius:10}}>
            <Text style={styles.cardTitle}>{group.vehicle.registration_number || group.vehicle.make_model || 'वाहन'}</Text>
            {group.documents.map(doc => <Text key={doc.type} style={[styles.cardSub,{color:doc.status==='approved'?GREEN:'#B26A20'}]}>{doc.label}: {docStatus[doc.status] || doc.status}</Text>)}
          </View>)}
          <Text style={styles.cardSub}>Approved Vehicles: {approvedVehicles}</Text>
          <Text style={styles.cardSub}>Online होने के लिए Driver Approval और कम-से-कम एक Active Approved Vehicle जरूरी है। Local Taxi की locality-based matching बेहतर करने के लिए अपने Active Service Areas चुनकर Save करें।</Text>
          <Button title="मेरे Service Areas" onPress={() => runBusy(async () => { const areas = await getDriverAvailableServiceAreas(); setDriverAreaRows(areas || []); setSelectedDriverAreaIds(driverProfile.service_areas?.length ? driverProfile.service_areas : (driverProfile.admin_service_areas || [])); go('serviceAreasDriver'); })} />
          <Button title="मेरे Documents" onPress={() => go('documents')} />
        </View> : null}
        <View style={styles.card}>
          <Text style={styles.cardTitle}>Replacement Driver Request</Text>
          <Text style={styles.cardSub}>केवल Devbhoomi Safar से स्वीकृत ड्राइवर चुनें। Request मंजूर होने से पहले वाहन कोई दूसरा Driver नहीं चला सकता।</Text>
          <TextInput fieldTitle={lang==='hi'?"Replacement Driver का मोबाइल":"Replacement driver mobile"} style={styles.input} value={replacementPhone} onChangeText={setReplacementPhone} keyboardType="phone-pad" placeholder={lang==='hi'?"जैसे: 98•••••••• (10 अंक)":"E.g. 98•••••••• (10 digits)"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title="Approved Driver खोजें" onPress={() => runBusy(async () => setReplacementCandidates(await searchApprovedReplacementDrivers(replacementPhone) || []))} />
          {replacementCandidates.map(candidate => <TouchableOpacity key={candidate.driver_id} style={styles.record} onPress={() => setForm(old => ({...old,replacement_driver_id:candidate.driver_id}))}>
            <Text style={styles.cardTitle}>{candidate.full_name || 'Approved Driver'}</Text>
            <Text style={styles.cardSub}>{candidate.phone || ''} · {form.replacement_driver_id===candidate.driver_id?'Selected':'Select'}</Text>
          </TouchableOpacity>)}
          {ownedVehicles.filter(v => v.active && v.verification_status === 'approved').map(v => <TouchableOpacity key={v.id} style={styles.record} onPress={() => setReplacementVehicleId(v.id)}>
            <Text style={styles.cardSub}>{replacementVehicleId===v.id?'✓ ':''}{v.registration_number} · {v.category}</Text>
          </TouchableOpacity>)}
          <TextInput fieldTitle={lang==='hi'?"अनुपस्थिति का कारण":"Reason for absence"} style={styles.input} value={replacementReason} onChangeText={setReplacementReason} placeholder={lang==='hi'?"जैसे: बीमारी या पारिवारिक काम":"E.g. Illness or family commitment"} placeholderTextColor={FORM_HINT_COLOR} />
          <TextInput fieldTitle={lang==='hi'?"छुट्टी शुरू होने की तारीख / समय (IST)":"Leave start date / time (IST)"} style={styles.input} value={replacementStart} onChangeText={setReplacementStart} placeholder={lang==='hi'?"जैसे: 2027-05-15T09:00:00+05:30":"E.g. 2027-05-15T09:00:00+05:30"} placeholderTextColor={FORM_HINT_COLOR} />
          <TextInput fieldTitle={lang==='hi'?"छुट्टी खत्म होने की तारीख / समय (IST)":"Leave end date / time (IST)"} style={styles.input} value={replacementEnd} onChangeText={setReplacementEnd} placeholder={lang==='hi'?"जैसे: 2027-05-16T18:00:00+05:30":"E.g. 2027-05-16T18:00:00+05:30"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title="Request Submit करें" onPress={() => runBusy(async () => { if (!form.replacement_driver_id || !replacementVehicleId) throw new Error('Approved Driver और Vehicle चुनें।'); await requestVehicleReplacementDriver({vehicleId:replacementVehicleId,replacementDriverId:form.replacement_driver_id,absenceReason:replacementReason,startsAt:replacementStart,endsAt:replacementEnd}); setReplacementChanges(await getMyVehicleDriverChanges() || []); Alert.alert('Request भेजी गई','वाहन मालिक की सहमति और Devbhoomi Safar की मंजूरी के बाद ही दूसरा ड्राइवर नियुक्त होगा।'); })} />
          <Button title="मेरी Requests Refresh करें" onPress={() => runBusy(async () => setReplacementChanges(await getMyVehicleDriverChanges() || []))} />
          {replacementChanges.map(item => <View key={item.request_id || item.id} style={styles.record}>
            <Text style={styles.cardSub}>{item.registration_number || item.vehicle_id} · {(item.status || item.request_status) === 'pending_admin' ? (lang === 'hi' ? 'Devbhoomi Safar की मंजूरी बाकी' : 'Awaiting Devbhoomi Safar approval') : (item.status || item.request_status)}</Text>
            {item.status === 'pending_owner' ? <Button title="Vehicle Owner Consent" onPress={() => runBusy(async () => { await approveVehicleReplacementAsOwner(item.request_id || item.id); setReplacementChanges(await getMyVehicleDriverChanges() || []); })} /> : null}
          </View>)}
        </View>
        {ownedVehicles.map(v => <View key={v.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{v.category} · {v.registration_number}</Text>
          <Text style={styles.cardSub}>{v.company || ''} {v.model || v.make_model || ''} · {v.seats} seats · {v.fuel_type || 'Fuel not set'} · {(v.facilities || []).join(', ')} · Vehicle Review: {v.verification_status || 'pending'} · {v.active ? 'Active' : 'Inactive'}</Text>
          {v.review_note ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>Devbhoomi Safar की ओर से कारण: {publicBrandMessage(v.review_note)}</Text> : null}
        </View>)}
        <Button title="Add vehicle" onPress={() => go('addVehicle')} />
      </>;
    }

    if (page === 'charDhamDriver') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी चारधाम यात्राएँ</Text>
        <Text style={styles.cardSub}>Devbhoomi Safar द्वारा आपको सौंपी गई चारधाम बुकिंग यहाँ दिखाई देंगी। ग्राहक का निजी मोबाइल नंबर यहाँ नहीं दिखाया जाता।</Text>
        {driverCharDhamBookings.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.package_title || (item.dham_option === 'four_dham' ? 'चारों धाम' : item.dham_option === 'two_dham' ? '2 धाम' : '1 धाम')}</Text>
          <Text style={styles.cardSub}>यात्रा तारीख: {item.travel_date} · यात्री: {item.passenger_count}</Text>
          <Text style={styles.cardSub}>पूरी गाड़ी का तय किराया: ₹{Number(item.vehicle_price).toLocaleString('en-IN')}</Text>
          <Text style={styles.cardSub}>बुकिंग स्थिति: {item.booking_status}</Text>
          <Text style={styles.cardSub}>यात्रा से पहले Devbhoomi Safar से पिकअप स्थान, यात्रा कार्यक्रम और संपर्क विवरण की पुष्टि करें।</Text>
        </View>)}
        {!driverCharDhamBookings.length ? <Text style={styles.empty}>अभी आपको कोई चारधाम बुकिंग असाइन नहीं हुई है।</Text> : null}
        <Button title="Refresh चारधाम बुकिंग" color="#4267A5" onPress={() => runBusy(async () => setDriverCharDhamBookings(await getDriverCharDhamBookings() || []))} />
      </>;
    }

    if (page === 'local') {
      fields = ['pickup', 'drop', 'vehicle'];
    } else if (page === 'personal') {
      fields = ['pickup', 'drop', 'date', 'time', 'vehicle'];
    } else if (page === 'sharing') {
      fields = [];
    } else if (page === 'taxi') {
      const localEnabled = platformServices.find(row => row.service_key === 'local_taxi')?.enabled === true;
      const outstationEnabled = platformServices.find(row => row.service_key === 'outstation_taxi')?.enabled === true;
      const sharingEnabled = platformServices.find(row => row.service_key === 'sharing_taxi')?.enabled === true;
      return (
        <>
          {localEnabled ? <Card title={label('local')} icon="🚖" onPress={() => go('local')} /> : null}
          {(outstationEnabled || sharingEnabled) ? <Card title={label('outstation')} icon="🚙" onPress={() => go('outstation')} /> : null}
          {!localEnabled && !outstationEnabled && !sharingEnabled ? <Text style={styles.empty}>{lang === 'hi' ? 'टैक्सी सेवाएँ Devbhoomi Safar पर शीघ्र शुरू होंगी।' : 'Taxi services will be available soon on Devbhoomi Safar.'}</Text> : null}
        </>
      );
    } else if (page === 'outstation') {
      const outstationEnabled = platformServices.find(row => row.service_key === 'outstation_taxi')?.enabled === true;
      const sharingEnabled = platformServices.find(row => row.service_key === 'sharing_taxi')?.enabled === true;
      return (
        <>
          {premiumActive && (outstationEnabled || sharingEnabled) ? <TripTypePreview allowRound={outstationEnabled || sharingEnabled} /> : null}
          {outstationEnabled ? <Card title={label('personal')} subtitle={lang === 'hi' ? 'पूरी गाड़ी का फिक्स रूट किराया' : 'Fixed route fare for the whole vehicle'} icon="🚗" onPress={() => go('personal',{trip_type:form.trip_type||'one_way'})} /> : null}
          {sharingEnabled ? <Card title={label('sharing')} subtitle={lang === 'hi' ? 'कुल रूट किराया confirmed सीटों में बाँटा जाएगा' : 'Route total is divided by confirmed seats'} icon="🚐" onPress={() => go('sharing',{trip_type:form.trip_type || 'one_way'})} /> : null}
          {!outstationEnabled && !sharingEnabled ? <Text style={styles.empty}>{lang === 'hi' ? 'आउटस्टेशन और शेयरिंग सेवाएँ Devbhoomi Safar पर शीघ्र शुरू होंगी।' : 'Outstation and Sharing services will be available soon on Devbhoomi Safar.'}</Text> : null}
        </>
      );
    } else if (page === 'charDham') {
      const names = { one_dham:'1 धाम', two_dham:'2 धाम', four_dham:'चारों धाम' };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>चारधाम यात्रा · Char Dham Yatra</Text>
        <Text style={styles.cardSub}>किराया पूरी गाड़ी का है, प्रति व्यक्ति नहीं। अंतिम किराया बुकिंग के समय सर्वर से तय होगा।</Text>
        {charDhamRates.map(rate => <TouchableOpacity key={rate.dham_option} onPress={() => setForm(current => ({...current,dham_option:rate.dham_option}))} style={[styles.record,{borderWidth:form.dham_option===rate.dham_option?2:1,borderColor:form.dham_option===rate.dham_option?'#E87524':'#D5DCE5'}]}>
          <Text style={styles.cardTitle}>{names[rate.dham_option] || rate.dham_option}</Text>
          <Text style={styles.cardSub}>₹{Number(rate.vehicle_price).toLocaleString('en-IN')} / पूरी गाड़ी · {rate.duration_days} दिन</Text>
          <Text style={styles.cardSub}>{form.dham_option===rate.dham_option?'✓ चुना गया':'चुनने के लिए टैप करें'}</Text>
        </TouchableOpacity>)}
        <Text style={styles.cardTitle}>यात्रा की तारीख (YYYY-MM-DD)</Text>
        <TextInput style={styles.input} value={form.travel_date || ''} placeholder={lang==='hi'?"YYYY-MM-DD (जैसे: 2027-05-15)":"YYYY-MM-DD (e.g. 2027-05-15)"} onChangeText={value=>setForm(current=>({...current,travel_date:value}))} />
        <Text style={styles.cardTitle}>कुल यात्री</Text>
        <TextInput placeholder={lang==='hi'?"जैसे: 4 (ड्राइवर के बिना)":"E.g. 4 (excluding driver)"} style={styles.input} keyboardType="number-pad" value={String(form.passenger_count ?? '1')} onChangeText={value=>setForm(current=>({...current,passenger_count:value}))} />
        <Button title="चारधाम बुकिंग अनुरोध भेजें" onPress={() => runBusy(async () => {
          if (!form.dham_option) throw new Error('पहले धाम पैकेज चुनें।');
          const date = String(form.travel_date || '');
          if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new Error('यात्रा तारीख YYYY-MM-DD में भरें।');
          const parsed = new Date(date+'T00:00:00');
          if (Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0,10)!==date) throw new Error('यात्रा की सही तारीख भरें।');
          const serviceSettings = await getPlatformServiceSettings();
          const charDhamEnabled = (serviceSettings || []).find(row => row.service_key === 'tour_packages')?.enabled === true;
          if (!charDhamEnabled) throw new Error((serviceSettings || []).find(row => row.service_key === 'tour_packages')?.customer_message || 'चारधाम बुकिंग सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।');
          await createCharDhamBooking({dhamOption:form.dham_option,travelDate:date,passengerCount:Number(form.passenger_count||1)});
          Alert.alert('अनुरोध भेज दिया गया','आपकी चारधाम बुकिंग Devbhoomi Safar के पास पहुँच गई है। गाड़ी और ड्राइवर Devbhoomi Safar तय करेगा।');
          go('tour');
        })} />
        <Button title="वापस Tour Packages" color="#4267A5" onPress={()=>go('tour')} />
      </>;
    } else if (page === 'myCharDhamBookings') {
      const names = { one_dham:'1 धाम', two_dham:'2 धाम', four_dham:'चारों धाम' };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी चारधाम बुकिंग</Text>
        {myCharDhamBookings.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.package_title || names[item.dham_option] || item.dham_option}</Text>
          <Text style={styles.cardSub}>यात्रा तारीख: {item.travel_date} · यात्री: {item.passenger_count}</Text>
          <Text style={styles.cardSub}>पूरी गाड़ी का किराया: ₹{Number(item.vehicle_price).toLocaleString('en-IN')}</Text>
          <Text style={styles.cardSub}>बुकिंग स्थिति: {item.booking_status}</Text>
          <Text style={styles.cardSub}>ड्राइवर और गाड़ी Devbhoomi Safar द्वारा तय किए जाएँगे।</Text>
        </View>)}
        {!myCharDhamBookings.length ? <Text style={styles.empty}>अभी आपकी कोई चारधाम बुकिंग नहीं है।</Text> : null}
        <Button title="Refresh बुकिंग" color="#4267A5" onPress={loadMyCharDhamBookings} />
        <Button title="वापस Tour Packages" onPress={() => go('tour')} />
      </>;
    } else if (page === 'tour') {
      return (
        <>
          <Button title={lang === 'hi' ? 'ऑनलाइन पैकेज लोड करें' : 'Load live packages'} onPress={loadTours} />
          <Button title="चारधाम यात्रा · पूरी गाड़ी की बुकिंग" onPress={loadCharDham} />
        <Button title="मेरी चारधाम बुकिंग देखें" color="#4267A5" onPress={loadMyCharDhamBookings} />
          {tourPackages.filter(p => !/char\\s*dham/i.test(String(p.title || ''))).length ? tourPackages.filter(p => !/char\\s*dham/i.test(String(p.title || ''))).map(p => (
            <Card key={p.id} title={p.title} subtitle={`वयस्क ₹${p.adult_price ?? p.price ?? '—'} · बच्चा ₹${p.child_price ?? '—'} · ${p.duration_days || '—'} दिन`} icon="🏔️" imageUri={p.image_url} onPress={() => {
              go('tourPackageDetail');
              setForm({ package_id: p.id, package_title: p.title, adults: '1', children: '0' });
            }} />
          )) : <Text style={styles.empty}>अभी कोई अन्य approved tour package उपलब्ध नहीं है।</Text>}
        </>
      );
    } else if (page === 'tourPackageDetail') {
      const selectedPackage = tourPackages.find(p => p.id === form.package_id);
      if (!selectedPackage) return <Text style={styles.empty}>{lang === 'hi' ? 'पैकेज उपलब्ध नहीं है। कृपया सूची दोबारा लोड करें।' : 'Package not available. Please reload the list.'}</Text>;
      const lines = value => Array.isArray(value) ? value : (typeof value === 'string' ? value.split('\n').filter(Boolean) : []);
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{selectedPackage.title}</Text>
        {selectedPackage.image_url ? <Image source={{uri:selectedPackage.image_url}} style={{width:'100%',height:190,borderRadius:12,marginBottom:10}} resizeMode="cover" /> : null}
        <Text style={styles.cardSub}>₹{selectedPackage.adult_price ?? selectedPackage.price ?? '—'} / {lang === 'hi' ? 'वयस्क' : 'adult'} · ₹{selectedPackage.child_price ?? '—'} / {lang === 'hi' ? 'बच्चा' : 'child'} · {selectedPackage.duration_days || '—'} {lang === 'hi' ? 'दिन' : 'days'}</Text>
        {!!selectedPackage.description ? <Text style={styles.infoText}>{selectedPackage.description}</Text> : <Text style={styles.cardSub}>{lang === 'hi' ? 'इस पैकेज का विवरण जल्द अपडेट होगा।' : 'Package description will be updated soon.'}</Text>}
        <Text style={styles.cardTitle}>{lang === 'hi' ? 'यात्रा कार्यक्रम' : 'Itinerary'}</Text>
        {lines(selectedPackage.itinerary).map((line, index) => <Text key={`it-${index}`} style={styles.cardSub}>{index + 1}. {line}</Text>)}
        <Text style={styles.cardTitle}>{lang === 'hi' ? 'शामिल सेवाएँ' : 'Included Services'}</Text>
        {lines(selectedPackage.inclusions).map((line, index) => <Text key={`in-${index}`} style={styles.cardSub}>✓ {line}</Text>)}
        <Text style={styles.cardTitle}>{lang === 'hi' ? 'शामिल नहीं' : 'Excluded Services'}</Text>
        {lines(selectedPackage.exclusions).map((line, index) => <Text key={`ex-${index}`} style={styles.cardSub}>• {line}</Text>)}
        <Button title={lang === 'hi' ? 'अभी बुक करें' : 'Book now'} onPress={() => { go('tourBooking'); setForm({ package_id:selectedPackage.id, message:selectedPackage.title, adults:'1', children:'0' }); }} />
        <Button title={lang === 'hi' ? 'कस्टम Enquiry भेजें' : 'Send enquiry'} color="#4267A5" onPress={() => { go('tourEnquiry'); setForm({ package_id:selectedPackage.id, package_title:selectedPackage.title, name:'', mobile:'', date:'', adults:'1', children:'0', message:'' }); }} />
        <Button title={lang === 'hi' ? 'पैकेज सूची पर वापस' : 'Back to packages'} color="#777" onPress={() => go('tour')} />
      </>;
    } else if (page === 'tourismExplorer') {
      const districts = [
        ['गढ़वाल','उत्तरकाशी'],['गढ़वाल','चमोली'],['गढ़वाल','रुद्रप्रयाग'],['गढ़वाल','टिहरी गढ़वाल'],['गढ़वाल','पौड़ी गढ़वाल'],['गढ़वाल','देहरादून'],['गढ़वाल','हरिद्वार'],
        ['कुमाऊँ','अल्मोड़ा'],['कुमाऊँ','बागेश्वर'],['कुमाऊँ','चंपावत'],['कुमाऊँ','नैनीताल'],['कुमाऊँ','पिथौरागढ़'],['कुमाऊँ','ऊधम सिंह नगर']
      ];
      const categories = [['all',lang==='hi'?'सभी श्रेणियाँ':'All categories'],['temple',lang==='hi'?'मंदिर':'Temples'],['religious',lang==='hi'?'धार्मिक स्थल':'Religious'],['lake',lang==='hi'?'झील':'Lakes'],['waterfall',lang==='hi'?'झरने':'Waterfalls'],['trek',lang==='hi'?'ट्रेक':'Treks'],['glacier',lang==='hi'?'ग्लेशियर':'Glaciers'],['valley',lang==='hi'?'घाटियाँ':'Valleys'],['wildlife',lang==='hi'?'वन्यजीव':'Wildlife'],['heritage',lang==='hi'?'ऐतिहासिक':'Heritage'],['village',lang==='hi'?'गाँव':'Villages'],['viewpoint',lang==='hi'?'दृश्य स्थल':'Viewpoints'],['adventure',lang==='hi'?'एडवेंचर':'Adventure'],['other',lang==='hi'?'अन्य':'Other']];
      const normalizedSearch = tourismSearch.trim().toLocaleLowerCase();
      const categoryName = (key) => (categories.find(([value]) => value === key)?.[1] || key);
      const visibleDestinations = tourismDestinations.filter(item => {
        const mandalMatch = tourismMandal === 'all' || item.mandal === tourismMandal;
        const districtMatch = tourismDistrict === 'all' || item.district === tourismDistrict;
        const categoryMatch = tourismCategory === 'all' || item.category === tourismCategory;
        const searchMatch = !normalizedSearch || `${item.name || ''} ${item.district || ''} ${item.locality || ''} ${item.description || ''}`.toLocaleLowerCase().includes(normalizedSearch);
        return mandalMatch && districtMatch && categoryMatch && searchMatch;
      });
      const chip = (value, label, active, onPress) => <TouchableOpacity key={value} onPress={onPress} style={{paddingVertical:8,paddingHorizontal:12,borderRadius:18,borderWidth:1,borderColor:active?GREEN:'#CBDCE8',backgroundColor:active?'#EAF1FF':'#fff',marginRight:7,marginBottom:7}}><Text style={{color:active?DARK:'#333',fontWeight:active?'700':'500'}}>{label}</Text></TouchableOpacity>;
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang==='hi'?'उत्तराखंड के पर्यटन स्थल':'Uttarakhand Destinations'}</Text>
        <Text style={styles.cardSub}>{lang==='hi'?'गढ़वाल और कुमाऊँ के मंदिर, झीलें, ट्रेक, गाँव और प्राकृतिक स्थल खोजें।':'Explore temples, lakes, treks, villages and natural places across Garhwal and Kumaon.'}</Text>
        <TextInput style={styles.input} placeholder={lang==='hi'?"जैसे: हर्षिल, गंगोत्री या जिला":"E.g. Harsil, Gangotri or a district"} value={tourismSearch} onChangeText={setTourismSearch} />
        <Text style={styles.fieldLabel}>{lang==='hi'?'मंडल चुनें':'Choose region'}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap'}}>{[ ['all',lang==='hi'?'दोनों मंडल':'Both regions'],['garhwal','गढ़वाल'],['kumaon','कुमाऊँ'] ].map(([v,l])=>chip(v,l,tourismMandal===v,()=>{setTourismMandal(v);setTourismDistrict('all');}))}</View>
        <Text style={styles.fieldLabel}>{lang==='hi'?'जिला चुनें':'Choose district'}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap'}}>{chip('all',lang==='hi'?'सभी जिले':'All districts',tourismDistrict==='all',()=>setTourismDistrict('all'))}{districts.filter(([m])=>tourismMandal==='all'||(tourismMandal==='garhwal'?m==='गढ़वाल':m==='कुमाऊँ')).map(([m,d])=>chip(d,d,tourismDistrict===d,()=>setTourismDistrict(d)))}</View>
        <Text style={styles.fieldLabel}>{lang==='hi'?'श्रेणी':'Category'}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap'}}>{categories.map(([v,l])=>chip(v,l,tourismCategory===v,()=>setTourismCategory(v)))}</View>
        <Text style={styles.cardSub}>{lang==='hi'?`कुल प्रकाशित स्थल: ${visibleDestinations.length}`:`Published destinations: ${visibleDestinations.length}`}</Text>
        {visibleDestinations.map(item=><Card key={item.id} title={item.name} subtitle={`${item.mandal==='garhwal'?'गढ़वाल':'कुमाऊँ'} · ${item.district}${item.locality?` · ${item.locality}`:''} · ${categoryName(item.category)}`} icon="📍" onPress={()=>{setSelectedTourismDestination(item);go('tourismDestinationDetail');}} />)}
        {!visibleDestinations.length?<Text style={styles.empty}>{lang==='hi'?'इस फ़िल्टर में अभी कोई प्रकाशित पर्यटन स्थल नहीं मिला। Devbhoomi Safar द्वारा नए स्थल प्रकाशित होने पर यहाँ दिखेंगे।':'No published destination matches these filters yet. New places will appear here after Devbhoomi Safar publishes them.'}</Text>:null}
        <Button title={lang==='hi'?'सूची Refresh करें':'Refresh list'} color="#4267A5" onPress={()=>runBusy(async()=>setTourismDestinations(await getPublishedTourismDestinations()||[]))}/>
      </>;
    } else if (page === 'tourismDestinationDetail') {
      const item = selectedTourismDestination;
      if (!item) return <Text style={styles.empty}>{lang==='hi'?'पर्यटन स्थल नहीं चुना गया।':'No destination selected.'}</Text>;
      const mapQuery = Number.isFinite(Number(item.latitude)) && Number.isFinite(Number(item.longitude)) && item.latitude != null && item.longitude != null ? `${item.latitude},${item.longitude}` : `${item.name}, ${item.district}, Uttarakhand`;
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{item.name}</Text>
        <Text style={styles.cardSub}>{item.mandal==='garhwal'?'गढ़वाल':'कुमाऊँ'} · {item.district}{item.locality?` · ${item.locality}`:''} · {item.terrain==='plain'?'Plain':'Hilly'}</Text>
        {!!item.description?<Text style={styles.infoText}>{item.description}</Text>:null}
        {item.altitude_m!=null?<Text style={styles.cardSub}>{lang==='hi'?'ऊँचाई':'Altitude'}: {item.altitude_m} m</Text>:null}
        {!!item.road_access?<Text style={styles.cardSub}>{lang==='hi'?'सड़क पहुँच':'Road access'}: {item.road_access}</Text>:null}
        {item.trek_distance_km!=null?<Text style={styles.cardSub}>{lang==='hi'?'ट्रेक दूरी':'Trek distance'}: {item.trek_distance_km} km</Text>:null}
        <Button title={lang==='hi'?'Google Maps में देखें':'View in Google Maps'} onPress={()=>Linking.openURL(`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(mapQuery)}`)}/>
        <Button title={lang==='hi'?'पर्यटन सूची पर वापस':'Back to destinations'} color="#777" onPress={()=>go('tourismExplorer')}/>
      </>;
    } else if (page === 'tourBooking') {
      fields = ['date', 'adults', 'children'];
    } else if (page === 'tourEnquiry') {
      fields = ['name','mobile','date','adults','children','message'];
    } else if (page === 'parcel') {
      fields = ['pickup', 'drop', 'date', 'sender_name', 'sender_mobile', 'receiver_name', 'receiver_mobile', 'parcel_description', 'parcel_weight', 'parcel_size'];
    } else if (page === 'register' && role === 'driver') {
      fields = ['name'];
    } else if (page === 'register' && role === 'vehicle_owner') {
      fields = ['name'];
    } else if (page === 'register' && role === 'hotel') {
      fields = ['name', 'owner_name', 'owner_phone', 'hotel_registration_number', 'address', 'hotel_facilities', 'message'];
    } else if (page === 'addVehicle') {
      fields = ['vehicle_company', 'vehicle_model', 'registration_number', 'seats', 'facilities'];
    } else if (page === 'publishTrip') {
      fields = role==='driver'?['pickup','drop','date','time']:['vehicle_id', 'pickup', 'drop', 'departure_at'];
    } else if (page === 'publishPersonalRoute') {
      fields = role==='driver'?['pickup','drop','date','time']:['vehicle_id', 'pickup', 'drop', 'date', 'time'];
    } else if (page === 'hotelLocation' && role === 'hotel') {
      fields = ['address'];

    } else if (page === 'availability' && role === 'hotel') {
      fields = ['room_id', 'date', 'available_count', 'price_override'];
    } else if (page === 'availability') {
      fields = ['date', 'message'];
    } else if (page === 'profile') {
      fields = ['name'];
    } else if (page === 'support') {
      fields = ['name', 'mobile', 'message'];
    } else if (page === 'tourPackageForm') {
      fields = ['title','description','adult_price','child_price','duration_days','itinerary','inclusions','exclusions'];
    } else if (page === 'tourismDestinationForm') {
      fields = ['name','slug','district','locality','description','altitude_m','road_access','trek_distance_km','source_url'];
    } else if (page === 'fares' && role === 'admin') {
      fields = ['area_type', 'vehicle_category', 'base_fare', 'minimum_fare', 'per_km', 'waiting_rate', 'night_rate', 'night_surcharge_percent', 'included_km', 'included_fare', 'discount_percent', 'active_from'];
    } else if (page === 'fares') {
      fields = ['vehicle', 'price', 'message'];
    } else if (page === 'ads') {
      fields = ['title', 'advertiser_type', 'image_path', 'message', 'start_at', 'end_at'];
    } else if (page === 'financialManagement') {
      fields = ['finance_partner_user_id','finance_penalty_amount','finance_penalty_reason'];
    } else if (page === 'paymentGateway') {
      fields = ['gateway_merchant_id','gateway_key_id','gateway_notes'];
    } else if (page === 'settings' && role === 'admin') {
      fields = ['name'];
    }

    if (page === 'ads' && role === 'admin') {
      const generateAdCopy = async () => {
        const prompt = String(form.ai_prompt || '').trim();
        if (!prompt) { Alert.alert('विज्ञापन का विवरण लिखें', 'जैसे होटल का नाम, ऑफर और जगह।'); return; }
        await runBusy(async () => {
          const { data, error } = await supabase.functions.invoke('admin-generate-ad-copy', { body: { prompt, language: lang === 'hi' ? 'Hindi' : 'English' } });
          if (error) {
            let detail = error.message || 'Edge Function request failed';
            let status = '';
            try {
              const response = error.context;
              if (response && typeof response.clone === 'function') {
                status = response.status ? ` (HTTP ${response.status})` : '';
                const responseBody = await response.clone().json().catch(() => null);
                if (responseBody?.error || responseBody?.message) detail = responseBody.error || responseBody.message;
                else if (responseBody && typeof responseBody === 'object') detail = JSON.stringify(responseBody);
                else if (response && typeof response.clone === 'function') {
                  const raw = await response.clone().text().catch(() => '');
                  if (raw) detail = raw.slice(0, 500);
                }
              }
            } catch (_) {}
            detail = `${detail}${status}`;
            if (/Failed to send a request|fetch failed|Network request failed/i.test(detail)) {
              detail = 'Supabase Edge Function तक कनेक्शन नहीं हुआ। इंटरनेट, Supabase URL और Function deployment जाँचें।';
            } else if (/OPENAI_API_KEY/i.test(detail)) {
              detail = 'Supabase में OPENAI_API_KEY Secret सेट नहीं है। Edge Functions → Secrets में API key जोड़ें।';
            } else if (/Admin permission required/i.test(detail)) {
              detail = 'इस खाते को Admin Owner/Operator अनुमति नहीं मिली है। Admin Access जाँचें।';
            } else if (/Invalid session|Login required/i.test(detail)) {
              detail = 'Login session समाप्त है। Admin खाते से दोबारा Login करें।';
            }
            throw new Error(detail);
          }
          if (!data?.title || !data?.message) throw new Error(data?.error || 'AI से विज्ञापन टेक्स्ट नहीं मिला।');
          setForm(old => ({ ...old, title: data.title, message: data.message }));
          Alert.alert('AI विज्ञापन तैयार', 'शीर्षक और संदेश भर दिए गए हैं। सेव करने से पहले जाँच लें।');
        });
      };
      const executeAdCommand = async () => {
        const command = String(form.ai_prompt || '').trim();
        if (!command) { Alert.alert('कमांड लिखें', 'उदाहरण: नया विज्ञापन बनाओ, ऋषिकेश होटल वाला विज्ञापन रोक दो, या विज्ञापन रिपोर्ट दिखाओ।'); return; }
        await runBusy(async () => {
          const { data: intent, error: intentError } = await supabase.functions.invoke('admin-interpret-ad-command', { body: { command } });
          if (intentError) throw new Error(intentError.message || 'AI कमांड समझने की सेवा उपलब्ध नहीं है।');
          const action = ['create','pause','activate','delete','report'].includes(intent?.action) ? intent.action : 'unknown';
          const targetQuery = String(intent?.target_query || '').toLowerCase().trim();
          const adBrief = String(intent?.ad_brief || command).trim();
          const refreshAds = async () => { const rows = await getAdminAds(); setRoleItems(rows || []); return rows || []; };
          const findTarget = (rows) => {
            if (!targetQuery) return null;
            const exactTitle = rows.filter(ad => String(ad.title || '').toLowerCase().trim() === targetQuery);
            if (exactTitle.length === 1) return exactTitle[0];
            const titleMatches = rows.filter(ad => String(ad.title || '').toLowerCase().includes(targetQuery));
            if (titleMatches.length === 1) return titleMatches[0];
            const terms = targetQuery.split(/\s+/).filter(x => x.length > 1);
            if (!terms.length) return null;
            const ranked = rows.map(ad => {
              const title = String(ad.title || '').toLowerCase();
              const message = String(ad.message || '').toLowerCase();
              return { ad, score: terms.reduce((score, term) => score + (title.includes(term) ? 2 : message.includes(term) ? 1 : 0), 0) };
            }).filter(item => item.score > 0).sort((a,b) => b.score - a.score);
            if (!ranked.length || (ranked[1] && ranked[1].score === ranked[0].score)) return null;
            return ranked[0].score >= terms.length ? ranked[0].ad : null;
          };
          const rows = await refreshAds();
          const isDelete = action === 'delete';
          const isPause = action === 'pause';
          const isActivate = action === 'activate';
          const isReport = action === 'report';
          const isCreate = action === 'create';
          if (isReport && !isCreate && !isPause && !isDelete) {
            const active = rows.filter(ad => ad.active).length;
            const pending = rows.filter(ad => ad.approval_status === 'pending').length;
            const paused = rows.filter(ad => !ad.active && ad.approval_status === 'approved').length;
            Alert.alert('विज्ञापन रिपोर्ट', `कुल: ${rows.length}\nActive: ${active}\nPending approval: ${pending}\nPaused: ${paused}`);
            go('adsList'); return;
          }
          if (isPause || isActivate || isDelete) {
            const target = findTarget(rows);
            if (!target) throw new Error('किस विज्ञापन पर कार्रवाई करनी है, उसका नाम कमांड में लिखें।');
            if (isDelete) {
              Alert.alert('स्थायी Delete की पुष्टि', `“${target.title || 'यह विज्ञापन'}” स्थायी रूप से हटेगा।`, [
                { text:'रद्द करें', style:'cancel' },
                { text:'Delete करें', style:'destructive', onPress:() => runBusy(async () => { await deleteAdminAd(target.id); const latest=await getAdminAds(); setRoleItems(latest || []); setActiveAds(current=>current.filter(item=>item.id!==target.id)); setActiveAdIndex(0); Alert.alert('सफल','विज्ञापन Delete हो गया।'); }) }
              ]); return;
            }
            if (isActivate) {
              await setAdminAdStatus(target.id, 'approved', true);
              await refreshAds();
              Alert.alert('विज्ञापन प्रकाशित', `“${target.title}” अब Approved और Active है।`);
              go('adsList'); return;
            }
            if (target.approval_status === 'approved' && target.active) {
              await setAdminAdStatus(target.id, 'approved', false);
              await refreshAds();
              Alert.alert('विज्ञापन रोक दिया', `“${target.title}” अब Active नहीं है।`);
            } else {
              Alert.alert('विज्ञापन पहले से बंद है', `“${target.title}” अभी प्रकाशित/Active नहीं है।`);
            }
            go('adsList'); return;
          }
          if (!isCreate) throw new Error('AI कमांड स्पष्ट नहीं समझ पाया। कृपया बताएं: नया विज्ञापन बनाना है, कौन-सा विज्ञापन रोकना/हटाना है, या रिपोर्ट चाहिए।');
          const { data, error } = await supabase.functions.invoke('admin-generate-ad-copy', { body: { prompt: adBrief, language: lang === 'hi' ? 'Hindi' : 'English' } });
          if (error) throw new Error(error.message || 'AI विज्ञापन सेवा उपलब्ध नहीं है।');
          if (!data?.title || !data?.message) throw new Error(data?.error || 'AI से पूरा विज्ञापन नहीं मिला।');
          let imagePath = null;
          try {
            const imageResult = await supabase.functions.invoke('admin-generate-ad-image', { body: { prompt: adBrief, title: data.title, language: lang === 'hi' ? 'Hindi' : 'English' } });
            if (!imageResult.error && imageResult.data?.image_base64) {
              imagePath = await uploadAdminAdImage({ uri:`data:image/png;base64,${imageResult.data.image_base64}`, name:`devbhoomi-ai-ad-${Date.now()}.png`, fileName:`devbhoomi-ai-ad-${Date.now()}.png`, mimeType:'image/png' });
            }
          } catch (imageError) { console.warn('AI ad banner generation/upload skipped:', imageError?.message || imageError); }
          const dateMatches = [intent?.start_date || null, intent?.end_date || null];
          const validDate = value => { const d = new Date(`${value}T00:00:00`); return Number.isFinite(d.getTime()) && d.toISOString().slice(0,10) === value; };
          if (dateMatches.some(value => value !== null && !validDate(value))) throw new Error('तारीख YYYY-MM-DD में सही लिखें, जैसे 2026-12-15।');
          if (dateMatches[0] && dateMatches[1] && dateMatches[1] < dateMatches[0]) throw new Error('End date, Start date से पहले नहीं हो सकती।');
          const startAt = dateMatches[0] ? new Date(`${dateMatches[0]}T00:00:00`).toISOString() : null;
          const endAt = dateMatches[1] ? new Date(`${dateMatches[1]}T23:59:59`).toISOString() : null;
          const placement = ['poster','devbhoomi_ticker','partner_ticker'].includes(intent?.placement) ? intent.placement : 'devbhoomi_ticker';
          const advertiserType = ['platform','hotel','taxi'].includes(intent?.advertiser_type) ? intent.advertiser_type : 'platform';
          if (placement === 'poster' && !imagePath) throw new Error('AI Poster का चित्र तैयार नहीं हुआ। विज्ञापन सेव नहीं किया गया; AI बैनर दोबारा बनाएँ या Gallery से फोटो चुनें।');
          const created = await createAdminAd({ advertiser_type: advertiserType, title: data.title, message: data.message, image_path: imagePath, start_at: startAt, end_at: endAt, placement });
          const adId = created?.id || created?.ad_id || created;
          await refreshAds();
          setForm(old => ({ ...old, title: data.title, message: data.message, ai_prompt: command }));
          go('adsList');
          Alert.alert('AI विज्ञापन Draft तैयार', `“${data.title}” सेव हो गया। ${imagePath ? 'AI बैनर भी अपलोड हुआ।' : 'AI बैनर उपलब्ध नहीं हुआ; इसे बाद में जोड़ा जा सकता है।'}\n${startAt ? `Start: ${dateMatches[0]}\n` : ''}${endAt ? `End: ${dateMatches[1]}\n` : ''}यह Pending/Inactive है; सार्वजनिक प्रकाशन से पहले Admin approval जरूरी है।${adId ? `\nID: ${adId}` : ''}`);
        });
      };
      const generateAdImage = async () => {
        const prompt = String(form.ai_prompt || form.message || form.title || '').trim();
        if (!prompt) { Alert.alert('विज्ञापन का विवरण लिखें', 'पहले बताएं कि किस चीज़ का विज्ञापन बनाना है।'); return; }
        await runBusy(async () => {
          const { data, error } = await supabase.functions.invoke('admin-generate-ad-image', { body: { prompt, title: form.title || '', language: lang === 'hi' ? 'Hindi' : 'English' } });
          if (error) {
            let detail = error.message || 'Edge Function request failed';
            let status = '';
            try {
              const response = error.context;
              if (response && typeof response.clone === 'function') {
                status = response.status ? ` (HTTP ${response.status})` : '';
                const responseBody = await response.clone().json().catch(() => null);
                if (responseBody?.error || responseBody?.message) detail = responseBody.error || responseBody.message;
                else if (responseBody && typeof responseBody === 'object') detail = JSON.stringify(responseBody);
                else if (response && typeof response.clone === 'function') {
                  const raw = await response.clone().text().catch(() => '');
                  if (raw) detail = raw.slice(0, 500);
                }
              }
            } catch (_) {}
            detail = `${detail}${status}`;
            if (/Failed to send a request|fetch failed|Network request failed/i.test(detail)) {
              detail = 'Supabase Edge Function तक कनेक्शन नहीं हुआ। इंटरनेट, Supabase URL और Function deployment जाँचें।';
            } else if (/OPENAI_API_KEY/i.test(detail)) {
              detail = 'Supabase में OPENAI_API_KEY Secret सेट नहीं है। Edge Functions → Secrets में API key जोड़ें।';
            } else if (/Admin permission required/i.test(detail)) {
              detail = 'इस खाते को Admin Owner/Operator अनुमति नहीं मिली है। Admin Access जाँचें।';
            } else if (/Invalid session|Login required/i.test(detail)) {
              detail = 'Login session समाप्त है। Admin खाते से दोबारा Login करें।';
            }
            throw new Error(detail);
          }
          if (!data?.image_base64) throw new Error(data?.error || 'AI से बैनर इमेज नहीं मिली।');
          setSelectedAdImage({ uri: `data:image/png;base64,${data.image_base64}`, fileName: `devbhoomi-ai-ad-${Date.now()}.png` });
          Alert.alert('AI बैनर तैयार', 'बैनर जोड़ा गया है। विज्ञापन सेव करने से पहले जाँच लें।');
        });
      };
      const chooseAdPhoto = async () => {
        try {
          const picked = await DocumentPicker.getDocumentAsync({
            type:['image/*','video/mp4','video/quicktime','video/webm','video/3gpp'],
            copyToCacheDirectory:true, multiple:true
          });
          const selection = mergeAdPickerSelection(selectedAdMedia, picked, { limit:4, visualOnly:true });
          if (!selection) return;
          setSelectedAdMedia(selection.assets);
          setSelectedAdImage(selection.firstImage);
        } catch (error) {
          Alert.alert('फोटो / वीडियो नहीं चुना गया', error?.message || 'कृपया फाइल दोबारा चुनें।');
        }
      };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>विज्ञापन प्रबंधन</Text>
        <Text style={styles.cardSub}>तीन अलग विकल्प — Poster और दोनों नीली पट्टियाँ एक-दूसरे से अलग रहेंगी।</Text>
        <View style={[styles.record,{borderWidth:1,borderColor:'#D7B56D'}]}>
          <Text style={styles.cardTitle}>✨ AI Advertisement Studio — Admin Only</Text>
          <Text style={styles.cardSub}>एक साधारण कमांड लिखें। AI नया विज्ञापन Draft बनाएगा, मौजूदा विज्ञापन रोकने/हटाने या रिपोर्ट देने में मदद करेगा। कोई नया विज्ञापन Admin approval के बिना सार्वजनिक नहीं होगा। Delete पर अलग पुष्टि माँगी जाएगी।</Text>
          <TextInput fieldTitle={lang==='hi'?"AI को क्या करना है?":"What should AI do?"} style={[styles.input,{minHeight:84,textAlignVertical:'top'}]} multiline value={form.ai_prompt || ''} onChangeText={v=>update('ai_prompt',v)} placeholder={lang==='hi'?"जैसे: उत्तरकाशी के होटल का विज्ञापन बनाओ":"E.g. Create an ad for a hotel in Uttarkashi"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title={busy ? 'AI काम कर रहा है…' : 'AI कमांड चलाएँ'} color="#173B8F" onPress={executeAdCommand} />
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
            <Button title="AI से टेक्स्ट बनाओ" color="#4267A5" onPress={generateAdCopy} />
            <Button title="AI से बैनर बनाओ" color="#4267A5" onPress={generateAdImage} />
          </View>
          {selectedAdImage?.uri && !selectedAdMedia.some(item=>item.uri===selectedAdImage.uri) ? <AdvertisementPreview items={adPreviewItems([selectedAdImage],selectedAdImage.uri)} lang={lang} emergencyActive={Boolean(localEmergency.active)}/> : null}
          <Text style={styles.cardSub}>AI सुविधा चलने के लिए Supabase में OPENAI_API_KEY Secret और तीनों Edge Functions active होना जरूरी है।</Text>
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>1. Poster — अधिकतम 4 फोटो / वीडियो</Text>
          <Text style={styles.cardSub}>फोटो और वीडियो दोनों स्वीकार होंगे। वीडियो की आवाज़ सुरक्षित रहेगी और Home Page पर native controls के साथ चलेगा।</Text>
          <Button title={selectedAdMedia.length ? 'और फोटो / वीडियो चुनें (अधिकतम 4)' : 'Poster फोटो / वीडियो चुनें'} color="#4267A5" onPress={chooseAdPhoto} />
          <Text style={styles.cardSub}>चुनी गई फाइलें: {selectedAdMedia.length}/4</Text>
          {selectedAdMedia.map((item,index)=><View key={item.uri || index} style={{ flexDirection:'row', alignItems:'center', gap:8 }}><Text style={[styles.cardSub,{ flex:1 }]}>{index+1}. {item.name || 'Poster media'} · {adAssetKind(item)==='video' ? 'वीडियो (ऑडियो सहित)' : 'फोटो'}</Text><TouchableOpacity accessibilityRole="button" accessibilityLabel={`फाइल ${index+1} हटाएँ`} onPress={()=>{ const remaining=selectedAdMedia.filter(asset=>asset.uri!==item.uri); setSelectedAdMedia(remaining); setSelectedAdImage(remaining.find(asset=>adAssetKind(asset)==='image') || null); }} style={{ padding:12 }}><Text style={{color:'#B3261E',fontWeight:'700'}}>हटाएँ</Text></TouchableOpacity></View>)}
          {selectedAdMedia.length>0 && <Text style={styles.cardSub}>सेव करते समय वीडियो की 20 सेकंड की सीमा जाँची जाएगी।</Text>}
          <AdvertisementPreview items={adPreviewItems(selectedAdMedia)} caption={form.poster_caption||''} lang={lang} emergencyActive={Boolean(localEmergency.active)}/>
          <Text style={styles.fieldLabel}>चारों Poster के नीचे दिखने वाली एक लाइन</Text>
          <TextInput style={styles.input} value={form.poster_caption || ''} onChangeText={v=>update('poster_caption',v)} placeholder={lang==='hi'?"जैसे: उत्तराखंड की यात्रा अब आसान":"E.g. Explore Uttarakhand with ease"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title="4 Poster सेव करें" onPress={()=>{ if(selectedAdMedia.length<1 || selectedAdMedia.length>4){Alert.alert('फोटो / वीडियो चुनें','कम से कम 1 और अधिकतम 4 फोटो / वीडियो चुनें।');return;} submit({ad_mode:'poster',placement:'poster',advertiser_type:'platform',title:'Devbhoomi Safar Poster',message:String(form.poster_caption||'')}); }} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>2. पहली नीली पट्टी — Devbhoomi Safar</Text>
          <Text style={styles.fieldLabel}>सिर्फ एक लाइन लिखें</Text>
          <TextInput style={styles.input} value={form.platform_ticker_text || ''} onChangeText={v=>update('platform_ticker_text',v)} placeholder={lang==='hi'?"जैसे: आज की यात्रा संबंधी जानकारी":"E.g. Today’s travel update"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title="पहली नीली पट्टी सेव करें" color="#173B8F" onPress={()=>{const value=String(form.platform_ticker_text||'').trim();if(!value){Alert.alert('टेक्स्ट लिखें','पहली नीली पट्टी के लिए एक लाइन लिखें।');return;}submit({ad_mode:'platform_ticker',placement:'devbhoomi_ticker',advertiser_type:'platform',title:value,message:value});}} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>3. दूसरी नीली पट्टी — Hotel / Taxi Partner</Text>
          <Text style={styles.fieldLabel}>सिर्फ एक लाइन लिखें</Text>
          <TextInput style={styles.input} value={form.partner_ticker_text || ''} onChangeText={v=>update('partner_ticker_text',v)} placeholder={lang==='hi'?"जैसे: होटल बुकिंग पर नया ऑफर":"E.g. New hotel booking offer"} placeholderTextColor={FORM_HINT_COLOR} />
          <Button title="दूसरी नीली पट्टी सेव करें" color="#173B8F" onPress={()=>{const value=String(form.partner_ticker_text||'').trim();if(!value){Alert.alert('टेक्स्ट लिखें','दूसरी नीली पट्टी के लिए एक लाइन लिखें।');return;}submit({ad_mode:'partner_ticker',placement:'partner_ticker',advertiser_type:'hotel',title:value,message:value});}} />
        </View>
        <Button title="विज्ञापन सूची / Edit / Pause" onPress={async()=>{const rows=await getAdminAds();setRoleItems(rows||[]);go('adsList');}} />
      </>;
    }

    if (page === 'tourPackageForm' && role === 'admin') {
      const chooseTourPackagePhoto = async () => {
        const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
        if (!permission.granted) { Alert.alert('अनुमति जरूरी', 'पैकेज फोटो चुनने के लिए Gallery की अनुमति दें।'); return; }
        const picked = await ImagePicker.launchImageLibraryAsync({ mediaTypes:['images'], allowsEditing:true, aspect:[16,9], quality:0.85 });
        if (!picked.canceled && picked.assets?.[0]) setSelectedTourPackagePhoto(picked.assets[0]);
      };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Tour Package Details / टूर पैकेज विवरण</Text>
        {form.image_url ? <Image source={{uri:form.image_url}} style={{width:'100%',height:170,borderRadius:12}} resizeMode="cover" /> : null}
        {selectedTourPackagePhoto ? <Image source={{uri:selectedTourPackagePhoto.uri}} style={{width:'100%',height:170,borderRadius:12}} resizeMode="cover" /> : null}
        <Button title={selectedTourPackagePhoto ? 'दूसरी पैकेज फोटो चुनें' : (form.image_path ? 'पैकेज फोटो बदलें' : 'Gallery से Package Photo चुनें')} color="#4267A5" onPress={chooseTourPackagePhoto} />
        <Text style={styles.cardSub}>JPG / PNG / WEBP · अधिकतम 5 MB · फोटो Admin upload करेगा और केवल Approved पैकेज ग्राहक देख पाएँगे।</Text>
        {[['title','पैकेज का नाम','Package name'],['description','पैकेज विवरण','Description'],['adult_price','वयस्क किराया (₹)','Adult price (₹)'],['child_price','बच्चे का किराया (₹)','Child price (₹)'],['duration_days','यात्रा अवधि (दिन)','Duration (days)'],['itinerary','दिनवार यात्रा कार्यक्रम','Day-wise itinerary'],['inclusions','पैकेज में शामिल','Inclusions'],['exclusions','पैकेज में शामिल नहीं','Exclusions']].map(([key,hi,en]) => { const multi = ['description','itinerary','inclusions','exclusions'].includes(key); const numeric = ['adult_price','child_price','duration_days'].includes(key); return <View key={key} style={styles.fieldWrap}><Text style={styles.fieldLabel}>{lang==='hi'?hi:en}</Text><TextInput style={[styles.input,multi?{minHeight:140,textAlignVertical:'top'}:null]} value={String(form[key] ?? '')} onChangeText={v=>update(key,v)} multiline={multi} keyboardType={numeric?'numeric':'default'} placeholder={formHint(key,lang,page,role)} placeholderTextColor={FORM_HINT_COLOR} />{getFormGuidance(key,lang,page,role)?.helper ? <Text style={styles.fieldHint}>{getFormGuidance(key,lang,page,role).helper}</Text> : null}</View>; })}
        <Button title="पैकेज सेव करें" onPress={submit} />
      </>;
    }

    if (page === 'settings' && role === 'admin') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Admin Account Settings / एडमिन अकाउंट सेटिंग्स</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardSub}>यहाँ केवल Admin Owner अपने Profile Name और ऐप की भाषा Preference बदल सकता है। Login Mobile Number यहाँ से नहीं बदलेगा।</Text>
          {renderField('name')}
          <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8 }}>
            <Button title={lang === 'hi' ? '✓ हिन्दी' : 'हिन्दी'} onPress={() => setLang('hi')} />
            <Button title={lang === 'en' ? '✓ English' : 'English'} onPress={() => setLang('en')} />
          </View>
          <Button title="Save Account Settings" onPress={submit} />
        </View>
        <View style={[styles.record, { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Security Money Controls / सिक्योरिटी मनी नियंत्रण</Text>
          <View style={{ flexDirection:'row', alignItems:'center', justifyContent:'space-between', marginTop:5 }}>
            <Text style={[styles.cardSub,{flex:1,marginRight:8}]}>वर्तमान स्थिति: {securityDepositSettings?.enabled ? 'ON / चालू' : 'OFF / बंद'}</Text>
            <View style={{ backgroundColor:securityDepositSettings?.enabled?'#FFF1E5':'#EAF6FD', borderRadius:10, paddingHorizontal:10, paddingVertical:6 }}>
              <Text style={{ color:securityDepositSettings?.enabled?'#B85C16':'#126A9A', fontSize:11, fontWeight:'900' }}>{securityDepositSettings?.enabled?'ON':'OFF'}</Text>
            </View>
          </View>
          <Text style={styles.cardSub}>Driver Registration और Hotel Owner Registration के लिए refundable Security Money की राशि Owner यहाँ तय करेगा। अभी यह नियंत्रण OFF ही रहेगा; कोई राशि जमा या charge नहीं होगी।</Text>
          <Text style={styles.fieldLabel}>Driver Security Money (₹)</Text>
          <TextInput style={styles.input} keyboardType="numeric" value={String(form.security_driver_amount ?? '0')} onChangeText={value=>update('security_driver_amount',value.replace(/[^0-9.]/g,''))} placeholder={lang==='hi'?"जैसे: 0 (निःशुल्क होने पर)":"E.g. 0 (if free)"} />
          <Text style={styles.fieldLabel}>Hotel Owner Security Money (₹)</Text>
          <TextInput style={styles.input} keyboardType="numeric" value={String(form.security_hotel_amount ?? '0')} onChangeText={value=>update('security_hotel_amount',value.replace(/[^0-9.]/g,''))} placeholder={lang==='hi'?"जैसे: 0 (निःशुल्क होने पर)":"E.g. 0 (if free)"} />
          <Text style={[styles.cardSub,{marginTop:5}]}>ध्यान दें: यह Admin control अभी केवल requirement और राशि सेट करता है। Registration payment collection, manual verification और downloadable receipt flow अलग से पूरा व test होने तक इसे OFF रखें।</Text>
          <Button title="Security Money Settings सेव करें" disabled={!securityDepositSettings} onPress={() => {
            const enabled = securityDepositSettings?.enabled === true;
            const driverAmount = Number(form.security_driver_amount || 0);
            const hotelAmount = Number(form.security_hotel_amount || 0);
            if (!Number.isFinite(driverAmount) || !Number.isFinite(hotelAmount) || driverAmount < 0 || hotelAmount < 0) {
              Alert.alert('राशि जाँचें','दोनों राशि सही और शून्य या उससे अधिक भरें।'); return;
            }
            if (enabled && (driverAmount <= 0 || hotelAmount <= 0)) {
              Alert.alert('राशि जरूरी है','Security Money ON करने के लिए Driver और Hotel Owner दोनों की राशि शून्य से अधिक होनी चाहिए।'); return;
            }
            Alert.alert('Security Money Settings', 'राशि सेव होगी। मौजूदा OFF/ON स्थिति नहीं बदलेगी।', [
              {text:'रद्द करें',style:'cancel'},
              {text:'सेव करें',onPress:()=>runBusy(async()=>{
                await saveAdminSecurityDepositSettings({enabled,driverAmount,hotelAmount,vehicleOwnerAmount:Number(securityDepositSettings?.vehicle_owner_amount ?? 0)});
                const latest=await getAdminSecurityDepositSettings();
                setSecurityDepositSettings(latest);
                Alert.alert('Settings सुरक्षित','Security Money की राशि अपडेट हो गई। ON/OFF स्थिति नहीं बदली।');
              })}
            ]);
          }} />
          <Text style={[styles.cardSub,{marginTop:8}]}>ON / OFF बदलने का नियंत्रण अगली सुरक्षित कार्य-चरण में जोड़ा जाएगा, जब Registration और Receipt flow पूरा हो जाएगा।</Text>
        </View>
      </>;
    }

    if (page === 'partnerSubscriptions' && role === 'admin' && adminMenuAllowed('partnerSubscriptions')) {
      const partnerTypes = [{id:'driver',label:'Driver'},{id:'hotel_owner',label:'Hotel Owner'},{id:'vehicle_owner',label:'Vehicle Owner'}];
      const refreshPlans = () => runBusy(async () => { const [settings, plans, subscriptions] = await Promise.all([getAdminPartnerSubscriptionSettings(), getAdminPartnerSubscriptionPlans(), getAdminPartnerSubscriptions()]); setAdminPartnerSubscriptionSettings(settings || { enabled:false }); setAdminPartnerSubscriptionPlans(plans || []); setAdminPartnerSubscriptions(subscriptions || []); });
      const changeSubscriptionMasterSwitch = (enabled) => runBusy(async () => {
        if (adminAccess?.admin_level !== 'owner') throw new Error('केवल Active Admin Owner Subscription Master Switch बदल सकता है।');
        await setAdminPartnerSubscriptionEnabled(enabled);
        const latest = await getAdminPartnerSubscriptionSettings();
        setAdminPartnerSubscriptionSettings(latest || { enabled:false });
        Alert.alert(enabled ? 'Subscription Controls ON' : 'Subscription Controls OFF', enabled
          ? 'अब Owner plans, free trials और manual subscription activation नियंत्रित कर सकता है। कोई automatic payment, security deposit या receipt नहीं बनेगी।'
          : 'Subscription controls बंद हैं। Registration और सामान्य partner app use पर कोई रोक नहीं लगेगी।');
      });
      const savePlan = () => runBusy(async () => {
        const plan = { id:String(form.partner_plan_id || '').trim(), partner_type:adminPartnerSubscriptionType, name:String(form.partner_plan_name || '').trim(), duration_days:form.partner_plan_duration || 30, price_inr:form.partner_plan_price || 0, trial_days:form.partner_plan_trial || 30, active:form.partner_plan_active === 'true' };
        if (!plan.id || !plan.name) throw new Error('Plan ID और Plan Name भरें।');
        await upsertAdminPartnerSubscriptionPlan(plan);
        const [plans, subscriptions] = await Promise.all([getAdminPartnerSubscriptionPlans(), getAdminPartnerSubscriptions()]);
        setAdminPartnerSubscriptionPlans(plans || []); setAdminPartnerSubscriptions(subscriptions || []);
        Alert.alert('Saved','Subscription Plan सेव हो गया।');
      });
      const startTrial = () => runBusy(async () => {
        const userId=String(form.partner_subscription_user_id || '').trim();
        if (!userId) throw new Error('Partner User ID भरें।');
        const end=await startAdminPartnerSubscriptionTrial(userId,adminPartnerSubscriptionType);
        setAdminPartnerSubscriptions(await getAdminPartnerSubscriptions() || []);
        Alert.alert('Trial Started',`Trial समाप्ति: ${new Date(end).toLocaleString()}`);
      });
      const activatePlan = () => runBusy(async () => {
        const userId=String(form.partner_subscription_user_id || '').trim();
        const planId=String(form.partner_plan_id || '').trim();
        if (!userId || !planId) throw new Error('Partner User ID और Plan ID भरें।');
        const end=await activateAdminPartnerSubscription(userId,adminPartnerSubscriptionType,planId,String(form.partner_subscription_note || ''));
        setAdminPartnerSubscriptions(await getAdminPartnerSubscriptions() || []);
        Alert.alert('Subscription Updated',`Expiry: ${new Date(end).toLocaleString()}`);
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Subscription Management / सदस्यता प्रबंधन</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Subscription Master Switch / सदस्यता मुख्य नियंत्रण</Text>
          <Text style={styles.cardSub}>वर्तमान स्थिति: {adminPartnerSubscriptionSettings?.enabled ? 'ON / चालू' : 'OFF / बंद'}</Text>
          <Text style={styles.cardSub}>OFF रहने पर नया trial या manual subscription activation नहीं होगा। Driver, Hotel Owner और Vehicle Owner का सामान्य registration तथा app use बाधित नहीं होगा। ON करने से कोई automatic payment, security deposit या receipt नहीं बनेगी।</Text>
          {adminAccess?.admin_level === 'owner' ? <Button title={adminPartnerSubscriptionSettings?.enabled ? 'Turn Subscription Controls OFF' : 'Turn Subscription Controls ON'} color={adminPartnerSubscriptionSettings?.enabled ? '#B45309' : '#1769AA'} onPress={() => adminPartnerSubscriptionSettings?.enabled
            ? Alert.alert('Turn OFF Subscription Controls?', 'Trials और manual subscription activation बंद हो जाएँगे। Existing records delete नहीं होंगे और सामान्य registration/use जारी रहेगा.', [{text:'Cancel',style:'cancel'},{text:'Confirm OFF',style:'destructive',onPress:() => changeSubscriptionMasterSwitch(false)}])
            : Alert.alert('Turn ON Subscription Controls?', 'यह केवल Owner को plans, trials और manual activation नियंत्रित करने देगा। कोई automatic charge या receipt नहीं बनेगी।', [{text:'Cancel',style:'cancel'},{text:'Confirm ON',onPress:() => changeSubscriptionMasterSwitch(true)}])} /> : <Text style={styles.cardSub}>केवल Active Admin Owner इस setting को बदल सकता है।</Text>}
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardSub}>Driver, Hotel Owner और Vehicle Owner के लिए plans, free trial और renewal। Security Deposit जमा नहीं होगा। यह activation स्वयं payment verify या payment receipt record नहीं करता। भुगतान की जाँच अलग से करें; legacy Driver Payment Review इससे अलग workflow है।</Text>
          <Text style={styles.cardTitle}>Partner Type</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{partnerTypes.map(item => <Button key={item.id} title={(adminPartnerSubscriptionType===item.id?'✓ ':'')+item.label} onPress={() => setAdminPartnerSubscriptionType(item.id)} />)}</View>
          <Text style={styles.cardTitle}>Plan Setup</Text>
          {renderField('partner_plan_id')}{renderField('partner_plan_name')}{renderField('partner_plan_duration','numeric')}{renderField('partner_plan_price','numeric')}{renderField('partner_plan_trial','numeric')}
          <Text style={styles.cardSub}>नया Plan डिफ़ॉल्ट रूप से OFF रहेगा। इसे Active करने के लिए Owner को स्पष्ट रूप से चुनना होगा।</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
            <Button title={form.partner_plan_active === 'true' ? 'Disable Plan' : '✓ Keep Plan OFF'} onPress={() => setForm(old => ({...old,partner_plan_active:'false'}))} />
            <Button title={form.partner_plan_active === 'true' ? '✓ Plan Enabled' : 'Enable Plan'} onPress={() => setForm(old => ({...old,partner_plan_active:'true'}))} />
          </View>
          <Button title="Save / Update Plan" onPress={savePlan} />
          <Button title="Refresh Plans" onPress={refreshPlans} />
          {(adminPartnerSubscriptionPlans || []).filter(x=>x.partner_type===adminPartnerSubscriptionType).map(plan => <View key={plan.id} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>{plan.name} · {plan.id}</Text><Text style={styles.cardSub}>₹{plan.price_inr} · {plan.duration_days} दिन · Trial {plan.trial_days} दिन · {plan.active?'Active':'Inactive'}</Text><Button title="इस Plan ID को चुनें" onPress={() => setForm(old=>({...old,partner_plan_id:plan.id,partner_plan_name:plan.name,partner_plan_duration:String(plan.duration_days),partner_plan_price:String(plan.price_inr),partner_plan_trial:String(plan.trial_days),partner_plan_active:String(plan.active)}))} /></View>)}
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Partner Trial / Activation / Renewal</Text>
          <Text style={styles.cardSub}>{adminPartnerSubscriptionSettings?.enabled ? 'Subscription controls ON हैं।' : 'Subscription controls OFF हैं। Trial और manual activation master switch ON होने तक बंद रहेंगे।'}</Text>
          {renderField('partner_subscription_user_id')}{renderField('partner_subscription_note')}
          <Button title="Start One-Time Free Trial" disabled={!adminPartnerSubscriptionSettings?.enabled} onPress={startTrial} />
          <Button title="Manual Activate / Renew (payment not verified)" disabled={!adminPartnerSubscriptionSettings?.enabled} onPress={() => Alert.alert('Payment Verification','यह action payment gateway या bank/UPI से payment verify नहीं करता और payment_verified=false ही रहेगा। क्या आप अलग से जाँच पूरी करने के बाद manual activation करना चाहते हैं?', [{text:'Cancel',style:'cancel'},{text:'Verified — Activate',onPress:activatePlan}])} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Partner Subscription Register / सदस्यता स्थिति</Text>
          <Text style={styles.cardSub}>यह सूची backend से पढ़ी जाती है। Expiry समय बीतने पर स्थिति Expired दिखाई जाएगी; यह सूची अपने-आप payment या renewal नहीं करती।</Text>
          {(adminPartnerSubscriptions || []).filter(row=>row.partner_type===adminPartnerSubscriptionType).map(row => <View key={`${row.partner_user_id}-${row.partner_type}`} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{row.partner_name || 'Partner'} · {row.status}</Text>
            <Text style={styles.cardSub}>User ID: {row.partner_user_id}</Text>
            <Text style={styles.cardSub}>Phone: {row.phone || '—'} · Plan: {row.plan_id || '—'}</Text>
            <Text style={styles.cardSub}>Trial expiry: {row.trial_ends_at ? new Date(row.trial_ends_at).toLocaleString() : '—'}</Text>
            <Text style={styles.cardSub}>Plan expiry: {row.current_period_end ? new Date(row.current_period_end).toLocaleString() : '—'}</Text>
            <Button title="इस Partner को चुनें" onPress={() => setForm(old=>({...old,partner_subscription_user_id:row.partner_user_id}))} />
          </View>)}
          {!adminPartnerSubscriptions?.some(row=>row.partner_type===adminPartnerSubscriptionType) ? <Text style={styles.cardSub}>इस श्रेणी में अभी कोई subscription record नहीं है।</Text> : null}
          <Button title="Refresh Subscription Register" onPress={refreshPlans} />
        </View>
        <Button title="Driver Subscription Payment Review" onPress={() => setPage('subscriptionPayments')} />
      </>;
    }

    if (page === 'paymentGateway' && role === 'admin') {
      const canEditGateway = adminAccess?.admin_level === 'owner';
      const choose = (field, value, title) => <Button title={(form[field] === value ? '✓ ' : '') + title} onPress={() => update(field, value)} />;
      const refreshGateway = () => runBusy(async () => { const [settings, rows] = await Promise.all([getAdminPaymentGatewaySettings(),getAdminPaymentTransactions({limit:100})]); setPaymentGatewaySettings(settings); setPaymentTransactions(rows || []); });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'पेमेंट गेटवे सेटिंग्स' : 'Payment Gateway Settings'}</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Gateway Provider / भुगतान प्रदाता</Text>
          <Text style={styles.cardSub}>{paymentGatewaySettings?.provider || 'none'} · {paymentGatewaySettings?.environment || 'test'} · {paymentGatewaySettings?.connection_status || 'not_connected'}</Text>
          <Text style={styles.cardSub}>{paymentGatewaySettings?.secret_configured ? 'Secret configured' : 'Secret not configured'} · {paymentGatewaySettings?.webhook_configured ? 'Webhook configured' : 'Webhook not configured'}</Text>
          {canEditGateway ? <>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{choose('gateway_provider','none','अभी नहीं')} {choose('gateway_provider','razorpay','Razorpay')} {choose('gateway_provider','cashfree','Cashfree')} {choose('gateway_provider','paytm','Paytm')} {choose('gateway_provider','other','Other')}</View>
            <Text style={styles.cardTitle}>Environment / Mode</Text>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{choose('gateway_environment','test','Test Mode')} {choose('gateway_environment','live','Live Mode')}</View>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{choose('gateway_status','not_connected','Not Connected')} {choose('gateway_status','disabled','Disabled')}</View>
            {renderField('gateway_merchant_id')}
            {renderField('gateway_key_id')}
            {renderField('gateway_notes')}
            <Text style={styles.cardSub}>केवल Merchant ID और Public Key ID का पहचान भाग रखें। Secret/API/Webhook Key या Supabase Service Role Key इस App में कभी न डालें। Test/Live चुनना भुगतान चालू नहीं करता।</Text>
            <Text style={styles.cardSub}>Subscription payments अभी gateway से connected नहीं हैं। वास्तविक server-side secret और verified webhook integration के बाद ही online payment चालू होगा।</Text>
            <Button title={lang === 'hi' ? 'Gateway Settings सुरक्षित करें' : 'Save Gateway Settings'} onPress={submit} />
          </> : <Text style={styles.cardSub}>{lang === 'hi' ? 'आपके पास Finance की केवल देखने की अनुमति है। Settings बदलने का अधिकार Admin Owner के पास है।' : 'You have read-only Finance access. Only the Admin Owner can change gateway settings.'}</Text>}
          <Button title="Refresh Gateway / Transactions" onPress={refreshGateway} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Payment Transaction History / भुगतान इतिहास</Text>
          <Text style={styles.cardSub}>यह सूची केवल trusted server/webhook से दर्ज transactions दिखाती है। कोई नकली payment success नहीं बनाया जाता।</Text>
          {(paymentTransactions || []).map(row => <View key={row.id} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>₹{Number(row.amount || 0).toFixed(2)} · {row.status} · {row.purpose}</Text>
            <Text style={styles.cardSub}>Provider: {row.provider} · Partner: {row.partner_type || '—'} · Ref: {row.provider_payment_id || row.provider_order_id || '—'}</Text>
            <Text style={styles.cardSub}>{row.created_at ? new Date(row.created_at).toLocaleString() : ''} · Refund: {row.refund_status}</Text>
          </View>)}
          {!paymentTransactions.length ? <Text style={styles.empty}>अभी कोई Gateway Transaction दर्ज नहीं है।</Text> : null}
        </View>
      </>;
    }

    if (page === 'financialManagement' && role === 'admin') {
      const financePermissions = Array.isArray(adminAccess?.permissions) ? adminAccess.permissions : [];
      const canManageFinance = adminAccess?.admin_level === 'owner' || financePermissions.includes('finance');
      if (!canManageFinance) throw new Error('Financial Management देखने की अनुमति नहीं है।');
      const totals = (adminFinancialSummary || []).reduce((acc,row) => ({
        outstanding: acc.outstanding + Number(row.penalty_outstanding || 0),
        penalties: acc.penalties + Number(row.total_penalties || 0),
        recovered: acc.recovered + Number(row.total_payout_recoveries || 0)
      }), {outstanding:0,penalties:0,recovered:0});
      const refreshFinance = () => runBusy(async () => {
        const [summary,ledger] = await Promise.all([getAdminPartnerFinancialSummary(),getAdminPartnerFinancialLedger({limit:200})]);
        setAdminFinancialSummary(summary || []); setAdminFinancialLedger(ledger || []);
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Admin Financial Management / वित्तीय प्रबंधन</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Penalty & Payout Recovery / जुर्माना और भुगतान समायोजन</Text>
          <Text style={styles.cardSub}>कुल दर्ज Penalty: ₹{totals.penalties.toFixed(2)} · अगली Payout से वसूली बाकी: ₹{totals.outstanding.toFixed(2)} · अब तक वसूली: ₹{totals.recovered.toFixed(2)}</Text>
          <Text style={styles.cardSub}>कोई Security Deposit नहीं लिया जाएगा और न ही किसी Deposit Balance से कटौती होगी। जुर्माना केवल अगली Payout / Settlement से adjust होगा।</Text>
          <Button title="Financial Report Refresh" onPress={refreshFinance} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Partner Penalty Register</Text>
          {(adminFinancialSummary || []).map((row,index) => <View key={`${row.user_id}-${row.partner_type}-${index}`} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{row.partner_type === 'driver' ? 'Driver' : row.partner_type === 'hotel_owner' ? 'Hotel Owner' : 'Vehicle Owner'} · {row.full_name || row.user_id}</Text>
            <Text style={styles.cardSub}>Phone: {row.phone || '—'} · User ID: {row.user_id}</Text>
            <Text style={styles.cardSub}>Penalty बकाया: ₹{Number(row.penalty_outstanding || 0).toFixed(2)} · कुल Penalty: ₹{Number(row.total_penalties || 0).toFixed(2)} · Payout Recovery: ₹{Number(row.total_payout_recoveries || 0).toFixed(2)}</Text>
          </View>)}
          {!adminFinancialSummary.length ? <Text style={styles.empty}>अभी कोई Penalty record उपलब्ध नहीं है।</Text> : null}
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Admin Penalty लगाएँ</Text>
          {renderField('finance_partner_user_id')}
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
            <Button title={form.finance_partner_type === 'driver' ? '✓ Driver' : 'Driver'} onPress={() => update('finance_partner_type','driver')} />
            <Button title={form.finance_partner_type === 'hotel_owner' ? '✓ Hotel Owner' : 'Hotel Owner'} onPress={() => update('finance_partner_type','hotel_owner')} />
            <Button title={form.finance_partner_type === 'vehicle_owner' ? '✓ Vehicle Owner' : 'Vehicle Owner'} onPress={() => update('finance_partner_type','vehicle_owner')} />
          </View>
          {renderField('finance_penalty_amount','numeric')}
          {renderField('finance_penalty_reason')}
          <Text style={styles.cardSub}>Penalty अगली Payout / Settlement से adjust होगी; Deposit से नहीं।</Text>
          <Button title="Penalty Ledger में दर्ज करें" color="#B3261E" onPress={submit} />
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Latest Financial Ledger · 200 Records</Text>
          {(adminFinancialLedger || []).filter(row => !String(row.entry_type || '').includes('security_deposit')).map(row => <View key={row.ledger_id} style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{row.partner_type} · {row.entry_type}</Text>
            <Text style={styles.cardSub}>₹{Number(row.amount || 0).toFixed(2)} · {row.description || ''}</Text>
            <Text style={styles.cardSub}>User: {row.user_id} · {row.created_at ? new Date(row.created_at).toLocaleString() : ''}</Text>
            {row.metadata?.reason ? <Text style={styles.cardSub}>कारण: {row.metadata.reason}</Text> : null}
          </View>)}
          {!adminFinancialLedger.filter(row => !String(row.entry_type || '').includes('security_deposit')).length ? <Text style={styles.empty}>अभी कोई Penalty / Payout Transaction नहीं है।</Text> : null}
        </View>
      </>;
    }

    if (page === 'supportChat' && (role === 'hotel' || role === 'admin')) {
      const openThread = async (thread) => {
        setChatThreadId(thread.id);
        const rows = await getHotelSupportMessages(thread.id);
        setChatMessages(rows || []);
      };
      const chooseChatFile = async () => {
        const picked = await DocumentPicker.getDocumentAsync({ type: ['image/*','application/pdf','text/plain','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document'], copyToCacheDirectory: true, multiple: false });
        if (!picked.canceled && picked.assets?.[0]) {
          const a = picked.assets[0];
          if (a.size && a.size > 10 * 1024 * 1024) { Alert.alert('File बड़ी है', 'अधिकतम 10 MB की file चुनें।'); return; }
          setChatAttachment({ uri: a.uri, name: a.name, mimeType: a.mimeType || 'application/octet-stream' });
        }
      };
      const sendChat = () => runBusy(async () => {
        if (role === 'hotel' && !form.hotel_id && !chatThreadId) throw new Error('पहले अपना होटल चुनें।');
        const sent = await sendHotelSupportMessage({ threadId: chatThreadId, hotelId: form.hotel_id, body: chatText, attachment: chatAttachment });
        setChatText(''); setChatAttachment(null);
        setChatThreadId(sent.thread_id);
        const rows = await getHotelSupportMessages(sent.thread_id); setChatMessages(rows || []);
        const threads = await getHotelSupportThreads(); setChatThreads(threads || []);
      });
      return <>
        {role === 'hotel' && !chatThreadId ? <>
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>अपनी बातचीत खोलें</Text>
          {chatThreads.map(th => <Card key={th.id} title={th.hotels?.name || `Hotel ${th.hotel_id}`} subtitle={`${th.status || 'open'} · पुरानी बातचीत`} icon="💬" onPress={() => runBusy(() => openThread(th))} />)}
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>नई सहायता बातचीत</Text>
          {ownedHotels.map(h => <Card key={h.id} title={h.name} subtitle={`${h.approval_status} · नई सहायता शुरू करें`} icon="🏨" onPress={() => update('hotel_id', h.id)} />)}
          {form.hotel_id ? <Text style={styles.cardSub}>चुना हुआ होटल: {ownedHotels.find(h => h.id === form.hotel_id)?.name}</Text> : null}
        </> : null}
        {role === 'admin' && !chatThreadId ? <>
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Hotel Owner Conversations</Text>
          {chatThreads.length ? chatThreads.map(th => <Card key={th.id} title={th.hotels?.name || `Hotel ${th.hotel_id}`} subtitle={`${th.status || 'open'} · ${th.updated_at || ''}`} icon="💬" onPress={() => runBusy(() => openThread(th))} />) : <Text style={styles.empty}>अभी कोई होटल संदेश नहीं आया है।</Text>}
        </> : null}
        {chatThreadId ? <>
          <Button title="← Conversations" color="#777" onPress={() => { setChatThreadId(null); setChatMessages([]); openHotelChat(); }} />
          <View style={styles.chatBox}>{chatMessages.map(m => <View key={m.id} style={[styles.chatBubble, { alignSelf: m.sender_id === sessionUser?.id ? 'flex-end' : 'flex-start' }]}>
            {!!m.body && <Text style={styles.cardTitle}>{m.body}</Text>}
            {!!m.attachment_name && <Button title={`📎 ${m.attachment_name}`} onPress={() => runBusy(async () => { const url = await getHotelChatAttachmentUrl(m.attachment_path); await Linking.openURL(url); })} color="#4267A5" />}
            <Text style={styles.cardSub}>{m.created_at ? new Date(m.created_at).toLocaleString() : ''}</Text>
          </View>)}</View>
        </> : null}
        {(role === 'hotel' && form.hotel_id || chatThreadId) ? <>
          <TextInput value={chatText} onChangeText={setChatText} placeholder={lang==='hi'?"जैसे: मेरी बुकिंग की स्थिति बताएं।":"E.g. Please confirm my booking status."} multiline style={[styles.input,{minHeight:70}]} />
          <Button title={chatAttachment ? `📎 ${chatAttachment.name}` : 'फोटो / PDF / Document जोड़ें'} onPress={chooseChatFile} color="#4267A5" />
          <Button title="संदेश भेजें" onPress={sendChat} />
        </> : null}
      </>;
    }

    if (page === 'supportInbox' && ['customer','driver','hotel','admin'].includes(role)) {
      const senderRole = role === 'hotel' ? 'hotel' : role === 'driver' ? 'driver' : role === 'admin' ? 'admin' : 'customer';
      const startSupport = () => runBusy(async () => {
        const created = await createUnifiedSupportThread({ subject: unifiedSupportSubject, body: unifiedSupportText, userRole: senderRole });
        setUnifiedSupportText(''); setUnifiedSupportSubject('');
        if (senderRole !== 'admin') {
          try { await requestSupportAiAnswer(created.id); } catch (aiError) { console.warn('Support AI unavailable; human support remains available:', aiError?.message || aiError); }
        }
        const rows = await getUnifiedSupportMessages(created.id);
        setUnifiedSupportThreadId(created.id); setUnifiedSupportMessages(rows || []);
        setUnifiedSupportThreads(await getUnifiedSupportThreads());
      });
      const replySupport = () => runBusy(async () => {
        await sendUnifiedSupportMessage({ threadId: unifiedSupportThreadId, body: unifiedSupportText, senderRole });
        setUnifiedSupportText('');
        if (senderRole !== 'admin') {
          try { await requestSupportAiAnswer(unifiedSupportThreadId); } catch (aiError) { console.warn('Support AI unavailable; human support remains available:', aiError?.message || aiError); }
        }
        setUnifiedSupportMessages(await getUnifiedSupportMessages(unifiedSupportThreadId));
        setUnifiedSupportThreads(await getUnifiedSupportThreads());
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{role === 'admin' ? 'सभी सहायता संदेश' : 'Help & Support'}</Text>
        {!unifiedSupportThreadId ? <>
          {role !== 'admin' ? <>
            <TextInput fieldTitle={lang==='hi'?"समस्या का विषय":"Issue subject"} value={unifiedSupportSubject} onChangeText={setUnifiedSupportSubject} placeholder={lang==='hi'?"जैसे: होटल बुकिंग की समस्या":"E.g. Hotel booking issue"} style={styles.input} />
            <TextInput fieldTitle={lang==='hi'?"समस्या का पूरा विवरण":"Describe the problem"} value={unifiedSupportText} onChangeText={setUnifiedSupportText} placeholder={lang==='hi'?"जैसे: मेरी होटल बुकिंग की पुष्टि नहीं हुई।":"E.g. My hotel booking was not confirmed."} multiline style={[styles.input,{minHeight:80}]} />
            <Button title="नई सहायता बातचीत शुरू करें" onPress={startSupport} />
          </> : null}
          {unifiedSupportThreads.map(th => <Card key={th.id} title={th.subject || 'Support'} subtitle={`${th.user_role} · ${th.status} · ${th.last_message_at ? new Date(th.last_message_at).toLocaleString() : ''}`} icon="💬" onPress={() => openUnifiedSupportThread(th)} />)}
          {!unifiedSupportThreads.length ? <Text style={styles.empty}>अभी कोई सहायता बातचीत नहीं है।</Text> : null}
        </> : <>
          <Button title="← बातचीत सूची" color="#777" onPress={() => { setUnifiedSupportThreadId(null); setUnifiedSupportMessages([]); openUnifiedSupport(); }} />
          <View style={styles.chatBox}>{unifiedSupportMessages.map(m => <View key={m.id} style={[styles.chatBubble,{alignSelf:m.sender_role === 'ai' || m.sender_role === 'admin' ? 'flex-start' : m.sender_id === sessionUser?.id ? 'flex-end' : 'flex-start'}]}>
            <Text style={styles.cardSub}>{['admin','operator'].includes(m.sender_role) ? 'Devbhoomi Safar Support' : m.sender_role === 'ai' ? 'Devbhoomi Safar AI सहायता' : m.sender_role}</Text>
            <Text style={styles.cardTitle}>{m.body}</Text>
            <Text style={styles.cardSub}>{m.created_at ? new Date(m.created_at).toLocaleString() : ''}</Text>
          </View>)}</View>
          {unifiedSupportThreads.find(th => th.id === unifiedSupportThreadId)?.status !== 'resolved' ? <>
            <TextInput value={unifiedSupportText} onChangeText={setUnifiedSupportText} placeholder={lang==='hi'?"अपना जवाब लिखें…":"Write your reply…"} multiline style={[styles.input,{minHeight:70}]} />
            <Button title="संदेश भेजें" onPress={replySupport} />
          </> : <Text style={styles.empty}>यह बातचीत बंद (Resolved) है।</Text>}
        </>}
      </>;
    }

    if (page === 'hotelDocuments' && role === 'hotel') {
      const chooseHotelDocument = async () => {
        const picked = await DocumentPicker.getDocumentAsync({
          type: ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'],
          copyToCacheDirectory: true, multiple: false
        });
        if (!picked.canceled && picked.assets?.[0]) setSelectedHotelDocument(picked.assets[0]);
      };
      const uploadHotelDocument = () => runBusy(async () => {
        if (!form.hotel_id || !selectedHotelDocument?.uri) throw new Error('होटल और दस्तावेज़ चुनना जरूरी है।');
        await uploadMyHotelDocument({
          hotelId: form.hotel_id, uri: selectedHotelDocument.uri,
          fileName: selectedHotelDocument.name, documentType
        });
        setSelectedHotelDocument(null);
        const rows = await getMyHotelDocuments(form.hotel_id);
        setHotelDocumentRows(rows || []);
        Alert.alert('दस्तावेज़ भेज दिया गया', 'आपका दस्तावेज़ Devbhoomi Safar को जाँच के लिए भेज दिया गया है।');
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>अपना होटल चुनें</Text>
        {ownedHotels.map(h => <Card key={h.id} title={h.name} subtitle={hotelSubtitle(h,lang)} icon="🏨" onPress={() => {
          update('hotel_id', h.id); setSelectedHotelDocument(null);
          runBusy(async () => { const rows = await getMyHotelDocuments(h.id); setHotelDocumentRows(rows || []); });
        }} />)}
        {form.hotel_id ? <>
          <Text style={styles.cardSub}>दस्तावेज़ का प्रकार चुनें</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{[['aadhaar','मालिक का Aadhaar'],['live_photo','मालिक की Live Photo'],['hotel_registration','Hotel Registration'],['other','अन्य दस्तावेज़']].map(([value,labelText]) => <Button key={value} compact selected={documentType===value} title={documentType===value ? `✓ ${labelText}` : labelText} color={documentType===value ? GREEN : '#173B8F'} onPress={() => { setDocumentType(value); setSelectedHotelDocument(null); }} />)}</View>
          {['license','insurance','pollution'].includes(documentType) ? <TextInput style={styles.input} value={driverDocumentExpiry} onChangeText={setDriverDocumentExpiry} placeholder={lang==='hi'?"YYYY-MM-DD (दस्तावेज़ पर लिखी समाप्ति)":"YYYY-MM-DD (expiry shown on document)"} placeholderTextColor={FORM_HINT_COLOR} /> : null}
        {documentType === 'live_photo' ? <Button title="कैमरा खोलकर मालिक की Live Photo लें" onPress={async () => { const permission = await ImagePicker.requestCameraPermissionsAsync(); if (!permission.granted) { Alert.alert('Camera अनुमति जरूरी','Live Photo लेने के लिए Camera permission दें।'); return; } const shot = await ImagePicker.launchCameraAsync({ mediaTypes:['images'], quality:0.8, allowsEditing:true }); if (!shot.canceled && shot.assets?.[0]) setSelectedHotelDocument({ ...shot.assets[0], name:`hotel-owner-live-${Date.now()}.jpg` }); }} /> : <Button title="Aadhaar / Registration PDF या फोटो चुनें" onPress={chooseHotelDocument} />}
          {selectedHotelDocument ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{lang==='hi'?'चुना गया दस्तावेज़':'Selected document'}</Text>
            <Text style={styles.cardSub}>{Math.round((selectedHotelDocument.size || 0) / 1024)} KB · अधिकतम 10 MB</Text>
            <Button title="Devbhoomi Safar को जाँच के लिए भेजें" onPress={uploadHotelDocument} />
          </View> : null}
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरे अपलोड किए दस्तावेज़</Text>
          {hotelDocumentRows.map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{row.document_type}</Text>
            <Text style={styles.cardSub}>स्थिति: {row.review_status || 'Pending'}</Text>
          </View>)}
        </> : <Text style={styles.empty}>दस्तावेज़ अपलोड करने से पहले होटल चुनें।</Text>}
      </>;
    }

    if (page === 'rooms' && role === 'hotel') {
      const L = (hi,en) => lang==='hi'?hi:en;
      const hotel = ownedHotels.find(item => item.id === form.hotel_id);
      const rooms = (hotel?.hotel_rooms || []).filter(room => !room.archived_at);
      const savedPhotos = hotelPhotoRows.filter(photo => photo.room_id === form.room_id && form.room_id && photo.approval_status !== 'rejected');
      const photos = form.room_photos || [];
      const pickHotel = h => runHotelBusy(async () => {
        const images = await getMyHotelImages(h.id);
        setHotelPhotoRows(images || []);
        setForm(roomDraft(h.id));
      });
      const editRoom = room => setForm(roomDraft(hotel.id, room));
      const newRoom = () => setForm(roomDraft(hotel.id));
      const choosePhoto = camera => runHotelBusy(async () => {
        if (savedPhotos.length + photos.length >= 3) throw friendlyError('photo_limit');
        const permission = camera ? await ImagePicker.requestCameraPermissionsAsync() : await ImagePicker.requestMediaLibraryPermissionsAsync();
        if (!permission.granted) throw friendlyError('permission');
        const picker = camera ? ImagePicker.launchCameraAsync : ImagePicker.launchImageLibraryAsync;
        const picked = await picker({mediaTypes:['images'],quality:1,allowsEditing:false});
        const asset = picked.assets?.[0];
        if (!picked.canceled && asset?.uri) setForm(old=>({...old,_saved:false,room_photos:[...(old.room_photos || []),{...asset,uploadKey:makePhotoUploadKey()}].slice(0,3-savedPhotos.length)}));
      });
      const saveRoom = addAnother => runHotelBusy(async () => {
        if (!hotel) throw friendlyError('hotel_select');
        const saved = await saveMyHotelRoom(form);
        // Keep the saved ID and remaining local photos on partial upload failure so retry edits, not duplicates.
        setForm(old=>({...old,room_id:saved.id}));
        setOwnedHotels(old=>old.map(h=>h.id!==hotel.id?h:{...h,hotel_rooms:[...(h.hotel_rooms||[]).filter(r=>r.id!==saved.id),saved]}));
        for (const asset of photos) {
          const photo = await uploadMyHotelImage({hotelId:hotel.id,roomId:saved.id,uri:asset.uri,width:asset.width,height:asset.height,fileSize:asset.fileSize,uploadKey:asset.uploadKey,imageType:'room',onProgress:setHotelPhotoPhase});
          setHotelPhotoRows(old=>[...old.filter(p=>p.id!==photo.id),photo]);
          setForm(old=>({...old,room_photos:(old.room_photos||[]).filter(p=>p.uploadKey!==asset.uploadKey)}));
        }
        setForm(addAnother ? roomDraft(hotel.id) : {...roomDraft(hotel.id,saved),_saved:true});
        setHotelPhotoPhase('refreshing');
        try { setOwnedHotels(await getMyHotels() || []); setHotelPhotoRows(await getMyHotelImages(hotel.id) || []); }
        catch(error) { if (__DEV__) console.log('Hotel room refresh:',error); }
        Alert.alert(L('सेव हो गया','Saved'),L('कमरे की जानकारी सेव है। होटल व फोटो की मंजूरी के बाद बुकिंग चालू करें।','Room details saved. Enable bookings after hotel and photo approval.'));
      });
      const dropdown = (field,title,options,example,helper) => {
        const selected = options.find(([key])=>key===form[field]);
        const expanded = form._dropdown===field;
        return <View style={styles.fieldWrap} pointerEvents={busy?'none':'auto'}>
          <Text style={styles.fieldLabel}>{title}</Text>
          <TouchableOpacity disabled={busy} accessibilityRole="button" accessibilityLabel={title} accessibilityState={{expanded}} style={[styles.input,{minHeight:48,justifyContent:'center'}]} onPress={()=>update('_dropdown',expanded?null:field)}>
            <View style={{flexDirection:'row',alignItems:'center',justifyContent:'space-between',gap:10}}>
              <Text style={{fontSize:15,flex:1,color:selected?'#111318':FORM_HINT_COLOR}}>{selected?.[1] || example}</Text><Text style={{color:GREEN,fontSize:17}}>▾</Text>
            </View>
          </TouchableOpacity>
          {!!helper && <Text style={styles.fieldHint}>{helper}</Text>}
          {selected?.[2] ? <Text style={styles.fieldHint}>{selected[2]}</Text> : null}
          {expanded && options.map(([key,caption,meaning])=><TouchableOpacity key={key} accessibilityRole="button" accessibilityState={{selected:form[field]===key}} style={[styles.input,{marginTop:4,backgroundColor:form[field]===key?'#E7F4FB':'white'}]} onPress={()=>setForm(old=>({...old,[field]:key,_dropdown:null,_saved:false}))}>
            <Text style={styles.cardTitle}>{form[field]===key?'✓ ':''}{caption}</Text>{meaning?<Text style={styles.fieldHint}>{meaning}</Text>:null}
          </TouchableOpacity>)}
        </View>;
      };
      const numberField = (key,title,stepper=false,min=0,max=500) => {
        const guidance = getFormGuidance(key,lang,page,role);
        return <View style={styles.fieldWrap} pointerEvents={busy?'none':'auto'}>
          <Text style={styles.fieldLabel}>{guidance?.label || title}</Text>
          <View style={{flexDirection:'row',alignItems:'center',gap:8}}>
            {stepper && <Button title="−" color="#4267A5" onPress={()=>update(key,stepRoomCount(form[key],-1,min,max))}/>}
            <TextInput editable={!busy} style={[styles.input,{flex:1}]} accessibilityLabel={guidance?.label || title} value={String(form[key]??'')} keyboardType={stepper?'number-pad':'decimal-pad'} onChangeText={value=>update(key,value)} placeholder={guidance?.placeholder} placeholderTextColor={FORM_HINT_COLOR}/>
            {stepper && <Button title="+" color="#173B8F" onPress={()=>update(key,stepRoomCount(form[key],1,min,max))}/>}
          </View>
          {!!guidance?.helper && <Text style={styles.fieldHint}>{guidance.helper}</Text>}
        </View>;
      };
      const choice = (key,title,yes,no) => <View style={styles.fieldWrap} pointerEvents={busy?'none':'auto'}>
        <Text style={styles.fieldLabel}>{title}</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
          <Button title={(form[key]===true?'✓ ':'')+yes} color={form[key]===true?GREEN:'#4267A5'} onPress={()=>update(key,true)}/>
          <Button title={(form[key]===false?'✓ ':'')+no} color={form[key]===false?GREEN:'#4267A5'} onPress={()=>update(key,false)}/>
        </View>
      </View>;
      const discardAnd = action => {
        if (hotelActionRef.current || busy) return;
        const empty = roomDraft(form.hotel_id);
        const changed = Object.keys(empty).some(key=>key!=='hotel_id' && JSON.stringify(form[key]??null)!==JSON.stringify(empty[key]??null));
        if (form._saved || !changed) {action();return;}
        Alert.alert(L('बदलाव छोड़ें?','Discard changes?'),L('बिना सेव किए बदलाव हट जाएँगे।','Unsaved changes will be lost.'),[{text:L('रुकें','Cancel'),style:'cancel'},{text:L('आगे बढ़ें','Continue'),onPress:action}]);
      };
      return <>
        {!ownedHotels.length ? <><Text style={styles.empty}>{L('पहले अपना होटल रजिस्टर करें।','Register your hotel first.')}</Text><Button title={L("होटल पंजीकरण","Register hotel")} onPress={()=>go('register')}/></> : null}
        {ownedHotels.length>1 && <><Text style={styles.sectionTitle}>{L('अपना होटल चुनें','Select your hotel')}</Text>{ownedHotels.map(h=><Card key={h.id} title={h.name} subtitle={hotelSubtitle(h,lang)} icon="🏨" onPress={()=>discardAnd(()=>pickHotel(h))}/>)}</>}
        {!hotel && ownedHotels.length===1 && <Card title={ownedHotels[0].name} subtitle={hotelSubtitle(ownedHotels[0],lang)} icon="🏨" onPress={()=>pickHotel(ownedHotels[0])}/>}
        {hotel && <>
          <View style={styles.record}>
            <Text style={styles.cardTitle}>{hotelName(hotel.name,lang)}</Text>
            <Text style={styles.cardSub}>{displayLocation(hotel.address)}</Text>
            <Text style={{color:hotel.approval_status==='approved'?GREEN:hotel.approval_status==='rejected'?'#B3261E':'#BA5700',fontWeight:'700'}}>{hotelStatus(hotel.approval_status,lang)}</Text>
          </View>
          <Text style={styles.sectionTitle}>{form.room_id?L('कमरे की जानकारी बदलें','Edit room'):L('नई कमरे की श्रेणी जोड़ें','Add room category')}</Text>
          <View style={styles.record}>
            {dropdown('room_type',lang==='hi'?'कमरे की श्रेणी (ग्राहक को दिखने वाला नाम)':'Room category (name shown to guests)',roomTypeOptions(lang),lang==='hi'?'जैसे: डीलक्स कमरा':'E.g. Deluxe Room',lang==='hi'?'यहाँ कमरे की श्रेणी चुनें; लोगों की संख्या और बिस्तर नीचे अलग भरें।':'Choose the advertised room category here; enter capacity and beds separately below.')}
            {numberField('total_inventory','इस प्रकार के कुल कमरे',true,1,500)}
            <Text style={styles.cardTitle}>{lang==='hi'?'एक कमरे में अधिकतम कितने मेहमान रह सकते हैं?':'Maximum guests in one room'}</Text>
            {numberField('max_adults','Adults / वयस्क',true,1,100)}
            {numberField('max_children','Children / बच्चे',true,0,100)}
            {dropdown('bed_type',lang==='hi'?'बिस्तरों की वास्तविक व्यवस्था':'Actual bed arrangement',bedTypeOptions(lang),lang==='hi'?'जैसे: 1 डबल बेड':'E.g. 1 Double Bed',lang==='hi'?'किंग-साइज़, डबल और 2 अलग सिंगल बेड बिस्तरों के विकल्प हैं, कमरे की श्रेणी नहीं।':'King-size, Double and 2 Single Beds describe the beds, not the room category.')}
            {choice('air_conditioned',L('वातानुकूलन','Air conditioning'),L('एसी','AC'),L('बिना एसी','Non-AC'))}
            {choice('attached_bathroom',L('संलग्न बाथरूम','Attached bathroom'),L('हाँ','Yes'),L('नहीं','No'))}
            {choice('hot_water',L('गीज़र / गर्म पानी','Geyser / hot water'),L('हाँ','Yes'),L('नहीं','No'))}
            {numberField('price_per_night','प्रति रात किराया (₹)')}
            {choice('gst_included',L('जीएसटी','GST'),L('किराये में शामिल','Included'),L('अलग','Extra'))}
            {form.gst_included===false && <Text style={styles.cardSub}>{L('GST अलग होने पर अंतिम कर-समेत किराया तय होने तक Booking चालू नहीं होगी।','If GST is extra, booking stays disabled until the tax-inclusive rate is set.')}</Text>}
            {numberField('extra_bed_charge','Extra Bed Charge (₹)')}
            <Text style={styles.cardTitle}>{L('कमरे की फोटो','Room photos')} ({savedPhotos.length+photos.length}/3)</Text>
            <Text style={styles.cardSub}>{L('3 साफ फोटो जोड़ें। मंजूरी से पहले ग्राहक को फोटो नहीं दिखेंगी।','Add 3 clear photos. Guests can see them after approval.')}</Text>
            {savedPhotos.map(p=><View key={p.id}>{p.image_url?<Image source={{uri:p.image_url}} style={{width:'100%',height:120,borderRadius:10}}/>:null}<Text style={styles.cardSub}>{hotelStatus(p.approval_status,lang)}</Text></View>)}
            {photos.map(photo=><View key={photo.uploadKey}><Image source={{uri:photo.uri}} style={{width:'100%',height:120,borderRadius:10}}/><Button title={L("फोटो हटाएँ","Remove photo")} color="#B3261E" onPress={()=>update('room_photos',photos.filter(p=>p.uploadKey!==photo.uploadKey))}/></View>)}
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}><Button title={L("कैमरा","Camera")} onPress={()=>choosePhoto(true)} disabled={savedPhotos.length+photos.length>=3}/><Button title={L("गैलरी","Gallery")} color="#4267A5" onPress={()=>choosePhoto(false)} disabled={savedPhotos.length+photos.length>=3}/></View>
            <Text style={styles.cardTitle}>{L('सुविधाएँ चुनें','Select facilities')}</Text>
            {ROOM_FACILITIES.map(facility=><TouchableOpacity key={facility} disabled={busy} onPress={()=>update('room_facilities',(form.room_facilities||[]).includes(facility)?form.room_facilities.filter(f=>f!==facility):[...(form.room_facilities||[]),facility])} style={{paddingVertical:10}}><Text style={styles.cardSub}>{(form.room_facilities||[]).includes(facility)?'☑':'☐'}  {lang==='hi'?({TV:'टीवी',WiFi:'वाई-फाई',Parking:'पार्किंग',Food:'खाना','Room Heater':'कमरा गर्म करने का हीटर',Balcony:'बालकनी','River View':'नदी का दृश्य'}[facility]||facility):facility}</Text></TouchableOpacity>)}
            {hotelProgress()}
            <Button title={L("+ दूसरी कमरे की श्रेणी जोड़ें","+ Save and add another room category")} color="#4267A5" onPress={()=>saveRoom(true)}/>
            <Button title={L("सेव करें","Save")} onPress={()=>saveRoom(false)}/>
          </View>
          <Text style={styles.sectionTitle}>{L('सेव किए गए कमरे','Saved rooms')}</Text>
          {!rooms.length && <Text style={styles.empty}>{L('अभी कोई Room Type नहीं जोड़ा गया।','No room categories added yet.')}</Text>}
          {rooms.map(room=><View key={room.id} style={styles.record}>
            <Card title={roomTypeLabel(room.room_type,lang)} subtitle={[room.total_inventory+(lang==='hi'?' कमरे':' rooms'),roomDetailLabel(room,lang),'₹'+room.price_per_night+(lang==='hi'?'/रात':'/night'),room.active?L('बुकिंग चालू','Bookings enabled'):L('बुकिंग बंद','Bookings disabled')].filter(Boolean).join(' · ')} icon="🛏️"/>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
              <Button title={L("बदलें","Edit")} color="#4267A5" onPress={()=>discardAnd(()=>editRoom(room))}/>
              <Button title={L("हटाएँ","Delete")} color="#B3261E" onPress={()=>Alert.alert(L('कमरा हटाएँ?','Remove room?'),L('यह कमरा नई बुकिंग में नहीं दिखेगा। पुरानी बुकिंग का रिकॉर्ड सुरक्षित रहेगा।','This room will not appear for new bookings. Existing booking records are retained.'),[{text:L('रद्द करें','Cancel'),style:'cancel'},{text:L('हटाएँ','Remove'),style:'destructive',onPress:()=>runHotelBusy(async()=>{await archiveMyHotelRoom(hotel.id,room.id);setOwnedHotels(await getMyHotels()||[]);if(form.room_id===room.id)newRoom();})}])}/>
            </View>
            <Button title={room.active?L('बुकिंग बंद करें','Disable bookings'):L('बुकिंग चालू करें','Enable bookings')} color={room.active?'#B3261E':GREEN} onPress={()=>runHotelBusy(async()=>{await setMyHotelRoomActive(room.id,!room.active);setOwnedHotels(await getMyHotels()||[]);})}/>
          </View>)}
          <Button title={L("+ नई कमरे की श्रेणी","+ New room category")} color="#4267A5" onPress={()=>discardAnd(newRoom)}/>
        </>}
      </>;
    }

    if (page === 'hotelPhotos' && role === 'hotel') {
      const L = (hi,en) => lang==='hi'?hi:en;
      const hotel = ownedHotels.find(h=>h.id===form.hotel_id);
      const type = form.image_type || 'gallery';
      const rooms = (hotel?.hotel_rooms || []).filter(room=>!room.archived_at);
      const room = rooms.find(room=>room.id===form.room_id);
      const selectedCount = hotelPhotoRows.filter(row=>row.room_id===room?.id && room && row.approval_status!=='rejected').length;
      const pickHotel = h => runHotelBusy(async()=>{
        const rows=await getMyHotelImages(h.id);
        setForm({hotel_id:h.id,image_type:'gallery'});setSelectedHotelPhoto(null);setHotelPhotoRows(rows||[]);
      });
      const chooseHotelPhoto = camera => runHotelBusy(async()=>{
        if (!hotel) throw friendlyError('hotel_select');
        if (type==='room'&&!room) throw friendlyError('room_select');
        if (type==='room'&&selectedCount>=3) throw friendlyError('photo_limit');
        const permission = camera ? await ImagePicker.requestCameraPermissionsAsync() : await ImagePicker.requestMediaLibraryPermissionsAsync();
        if (!permission.granted) throw friendlyError('permission');
        const picker = camera ? ImagePicker.launchCameraAsync : ImagePicker.launchImageLibraryAsync;
        const picked = await picker({mediaTypes:['images'],quality:1,allowsEditing:false});
        if (!picked.canceled && picked.assets?.[0]?.uri) setSelectedHotelPhoto({...picked.assets[0],uploadKey:makePhotoUploadKey()});
      });
      const uploadHotelPhoto = () => runHotelBusy(async()=>{
        if (!hotel) throw friendlyError('hotel_select');
        if (!selectedHotelPhoto?.uri) throw friendlyError('photo_select');
        if (type==='room'&&!room) throw friendlyError('room_select');
        const asset=selectedHotelPhoto;
        const saved=await uploadMyHotelImage({hotelId:hotel.id,roomId:type==='room'?room.id:null,uri:asset.uri,width:asset.width,height:asset.height,fileSize:asset.fileSize,uploadKey:asset.uploadKey,imageType:type,onProgress:setHotelPhotoPhase});
        setSelectedHotelPhoto(null);
        setHotelPhotoRows(old=>[saved,...old.filter(row=>row.id!==saved.id)]);
        setHotelPhotoPhase('refreshing');
        try { setHotelPhotoRows(await getMyHotelImages(hotel.id)||[]); }
        catch(error) { if (__DEV__) console.log('Hotel photo refresh:',error); }
        Alert.alert(L('फोटो भेज दी गई','Photo submitted'),L('फोटो मंजूरी के लिए भेज दी गई है।','Your photo has been submitted for approval.'));
      });
      const canChoose=type!=='room'||(!!room&&selectedCount<3);
      return <>
        {!ownedHotels.length && <><Text style={styles.empty}>{L('पहले अपना होटल पंजीकृत करें।','Register your hotel first.')}</Text><Button title={L('होटल पंजीकरण','Register hotel')} onPress={()=>go('register')}/></>}
        {ownedHotels.length>1 && <Text style={styles.sectionTitle}>{L('अपना होटल चुनें','Select your hotel')}</Text>}
        {(!hotel||ownedHotels.length>1) && ownedHotels.map(h=><Card key={h.id} title={hotelName(h.name,lang)} subtitle={hotelSubtitle(h,lang)} icon="🏨" onPress={()=>pickHotel(h)}/>)}
        {hotel && <>
          <View style={styles.record}>
            <Text style={styles.cardTitle}>{hotelName(hotel.name,lang)}</Text>
            {!!displayLocation(hotel.address)&&<Text style={styles.cardSub}>{displayLocation(hotel.address)}</Text>}
            <Text style={{color:hotel.approval_status==='approved'?GREEN:hotel.approval_status==='rejected'?'#B3261E':'#BA5700',fontWeight:'700'}}>{hotelStatus(hotel.approval_status,lang)}</Text>
          </View>
          <Text style={styles.fieldLabel}>{L('किस तरह की फोटो जोड़नी है?','What kind of photo are you adding?')}</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{['exterior','room','gallery'].map(value=><Button key={value} compact selected={type===value} title={(type===value?'✓ ':'')+hotelImageType(value,lang)} color={type===value?GREEN:'#173B8F'} onPress={()=>{if(hotelActionRef.current)return;setForm(old=>({...old,image_type:value,room_id:null}));setSelectedHotelPhoto(null);}}/>)}</View>
          {type==='room' && <>
            <Text style={styles.fieldLabel}>{L('किस कमरे की फोटो है?','Which room is shown?')}</Text>
            {!rooms.length ? <><Text style={styles.empty}>{L('पहले कमरे की जानकारी जोड़ें।','Add your room details first.')}</Text><Button title={L('कमरे और किराया','Rooms & rates')} onPress={()=>go('rooms',roomDraft(hotel.id))}/></> : rooms.map(r=><TouchableOpacity key={r.id} disabled={busy} accessibilityRole="button" accessibilityState={{selected:room?.id===r.id}} style={[styles.record,{borderWidth:1,borderColor:room?.id===r.id?GREEN:'#DCE7EF'}]} onPress={()=>{if(hotelActionRef.current)return;update('room_id',r.id);setSelectedHotelPhoto(null);}}><Text style={styles.cardTitle}>{room?.id===r.id?'✓ ':''}{roomTypeLabel(r.room_type,lang)} · ₹{r.price_per_night}</Text><Text style={styles.cardSub}>{roomDetailLabel(r,lang)}</Text></TouchableOpacity>)}
            {room && <Text style={styles.cardSub}>{L('कमरे की फोटो','Room photos')}: {selectedCount}/3</Text>}
          </>}
          <Text style={styles.fieldHint}>{L('साफ JPG, JPEG, PNG या WEBP फोटो चुनें।','Choose a clear JPG, JPEG, PNG or WEBP photo.')}</Text>
          <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
            <Button title={L('कैमरा खोलें','Open camera')} onPress={()=>chooseHotelPhoto(true)} disabled={!canChoose}/>
            <Button title={L('गैलरी से चुनें','Choose from gallery')} color="#4267A5" onPress={()=>chooseHotelPhoto(false)} disabled={!canChoose}/>
          </View>
          {selectedHotelPhoto && <View style={styles.record}>
            <Image source={{uri:selectedHotelPhoto.uri}} style={{width:'100%',height:190,borderRadius:10}} resizeMode="cover"/>
            <Text style={styles.cardSub}>{L('चुनी हुई फोटो','Selected photo')}</Text>
            {hotelProgress()}
            <Button title={L('मंजूरी के लिए फोटो भेजें','Submit photo for approval')} onPress={uploadHotelPhoto} disabled={!canChoose}/>
            <Button title={L('फोटो हटाएँ','Remove selected photo')} color="#B3261E" onPress={()=>{if(!hotelActionRef.current)setSelectedHotelPhoto(null);}}/>
          </View>}
          {!selectedHotelPhoto && hotelProgress()}
          <Text style={styles.sectionTitle}>{L('मेरी अपलोड की गई फोटो','My uploaded photos')}</Text>
          <Button title={L('फोटो सूची ताज़ा करें','Refresh photos')} color="#4267A5" onPress={()=>runHotelBusy(async()=>setHotelPhotoRows(await getMyHotelImages(hotel.id)||[]))}/>
          {!hotelPhotoRows.length && <Text style={styles.empty}>{L('अभी कोई फोटो नहीं है।','No photos yet.')}</Text>}
          {hotelPhotoRows.filter(row=>row.hotel_id===hotel.id).map(row=><View key={row.id} style={styles.record}>
            {row.image_url ? <Image source={{uri:row.image_url}} style={{width:'100%',height:150,borderRadius:10}} resizeMode="cover"/>:<Text style={styles.cardSub}>{L('फोटो देखने के लिए सूची ताज़ा करें।','Refresh the list to view this photo.')}</Text>}
            <Text style={styles.cardTitle}>{hotelImageType(row.image_type,lang)}</Text>
            <Text style={{color:row.approval_status==='approved'?GREEN:row.approval_status==='rejected'?'#B3261E':'#BA5700'}}>{hotelStatus(row.approval_status,lang)}{row.is_cover?L(' · मुख्य फोटो',' · Cover photo'):''}</Text>
          </View>)}
        </>}
      </>;
    }

    const chooseAdminAdImage = async () => {
      try {
        const picked = await DocumentPicker.getDocumentAsync({
          type:['image/*','video/*','application/pdf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','text/plain','audio/*'],
          copyToCacheDirectory:true, multiple:true
        });
        const selection = mergeAdPickerSelection(selectedAdMedia, picked, { limit:12 });
        if (!selection) return;
        setSelectedAdMedia(selection.assets);
        setSelectedAdImage(selection.firstImage);
      } catch (error) {
        Alert.alert('फाइल नहीं चुनी गई', error?.message || 'कृपया फाइल दोबारा चुनें।');
      }
    };

    if (fields.length) {
      const selectedTourPackage = page === 'tourBooking' ? tourPackages.find(p => p.id === form.package_id) : null;
      const tourAdults = Math.max(1, Number(form.adults || 1));
      const tourChildren = Math.max(0, Number(form.children || 0));
      const tourAdultRate = Number(selectedTourPackage?.adult_price ?? selectedTourPackage?.price ?? 0);
      const tourChildRate = Number(selectedTourPackage?.child_price ?? 0);
      const tourTotal = tourAdults * tourAdultRate + tourChildren * tourChildRate;
      const renderFields = items => items.map((f) => ((f === 'area_type' || f === 'vehicle_category') && page === 'fares' && role === 'admin') || (f === 'vehicle' && ['local','personal'].includes(page)) ? null : renderField(f, f === 'mobile' ? 'phone-pad' : (['adults','children','guests','quantity','seats','total_seats','fare_per_seat','total_route_fare','price_per_night','total_inventory','adult_price','child_price','duration_days','plain_rate_per_km','hill_rate_per_km','waiting_rate_per_hour','base_fare','minimum_fare','per_km','waiting_rate','night_rate','included_km','included_fare','discount_percent'].includes(f) ? 'numeric' : 'default')));
      const routeFields = premiumActive && ['local','personal','parcel'].includes(page) ? fields.filter(field=>['pickup','drop','date','time'].includes(field)) : [];
      const remainingFields = fields.filter(field=>!routeFields.includes(field));
      const formSections = page==='parcel' ? [{keys:['sender_name','sender_mobile'],hi:'भेजने वाला',en:'Sender'},{keys:['receiver_name','receiver_mobile'],hi:'प्राप्तकर्ता',en:'Receiver'},{keys:['parcel_description','parcel_weight','parcel_size'],hi:'पार्सल की जानकारी',en:'Parcel details'}] : page==='register' && role==='hotel' ? [{keys:['name','owner_name','owner_phone'],hi:'होटल और मालिक की जानकारी',en:'Property and owner details'},{keys:['hotel_registration_number','address','hotel_facilities','message'],hi:'होटल का विवरण',en:'Property details'}] : [];
      const groupedFields = formSections.flatMap(section=>section.keys);
      return (
        <>
          {page==='personal'?<><TripTypePreview />{form.trip_type==='round'?<View style={premiumLayout.formGroup}><Text style={premiumLayout.groupTitle}>{lang==='hi'?'वापसी की यात्रा':'Return journey'}</Text>{renderField('return_date')}{renderField('return_time')}</View>:null}</>:null}
          {page==='personal'?insuranceTargetNotice():null}
          {page==='publishTrip' && role==='driver' ? <><TripTypePreview />{form.trip_type==='round'?<View style={premiumLayout.formGroup}><Text style={premiumLayout.groupTitle}>{lang==='hi'?'वापसी की यात्रा (Drop से Pickup)':'Return departure (Drop to Pickup)'}</Text>{renderField('return_date')}{renderField('return_time')}</View>:null}</>:null}
          {routeFields.length ? <View style={premiumLayout.formGroup}><Text style={premiumLayout.groupTitle}>{lang==='hi'?'यात्रा की जानकारी':'Trip details'}</Text>{renderFields(routeFields)}</View> : null}
            {page === 'personal' ? <View style={{ marginTop: 10, gap: 8 }}>
              <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'बीच के Stops' : 'Intermediate stops'}</Text>
              {(form.stops || []).map((stop, index) => <View key={`stop-${index}`} style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                <Text style={styles.cardSub}>{index + 1}.</Text>
                <View style={{ flex: 1 }}>
                  <TextInput testID={`dsafar-personal-stop-${index+1}`} value={stop.address || ''} placeholder={lang === 'hi' ? `स्टॉप ${index + 1}: जगह का नाम या पता` : `Stop ${index + 1}: place name or address`} onChangeText={value => onStopTextChange(index, value)} onFocus={() => focusLocationField(`stop-${index}`)} style={[styles.input, { minHeight: 44 }]} />
                  {activeLocationField === `stop-${index}` && locationSuggestions.length > 0 ? <View style={styles.locationSuggestions}>{locationSuggestions.map(item => <TouchableOpacity key={item.placeId} style={styles.locationSuggestion} onPress={() => runBusy(() => chooseStopPlace(index, item))}><Text style={styles.cardTitle}>{item.mainText}</Text><Text style={styles.cardSub}>{item.secondaryText || item.description}</Text></TouchableOpacity>)}</View> : null}
                </View>
                <View style={{ gap: 3 }}>
                  <Button title="↑" color="#4267A5" onPress={() => setForm(old => { const items = [...(old.stops || [])]; if (index > 0) [items[index - 1], items[index]] = [items[index], items[index - 1]]; return { ...old, ...clearTaxiRouteSnapshot, stops: items }; })} />
                  <Button title="↓" color="#4267A5" onPress={() => setForm(old => { const items = [...(old.stops || [])]; if (index < items.length - 1) [items[index + 1], items[index]] = [items[index], items[index + 1]]; return { ...old, ...clearTaxiRouteSnapshot, stops: items }; })} />
                  <Button title="×" color="#B3261E" onPress={() => setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, stops: (old.stops || []).filter((_, i) => i !== index) }))} />
                </View>
              </View>)}
              {(form.stops || []).length < 2 ? <Button testID="dsafar-personal-add-stop" accessibilityLabel={lang === 'hi' ? '+ Stop जोड़ें' : '+ Add stop'} title={lang === 'hi' ? '+ Stop जोड़ें' : '+ Add stop'} color="#4267A5" onPress={() => setForm(old => ({ ...old, ...clearTaxiRouteSnapshot, stops: [...(old.stops || []), { address: '' }] }))} /> : null}
              <Text style={styles.cardSub}>{lang === 'hi' ? 'Stops का क्रम ऊपर से नीचे रहेगा। जगह बदलते ही Route अपने-आप अपडेट होगा।' : 'Stops are visited in the order shown. The route updates automatically when a place changes.'}</Text>
            </View> : null}
          {page === 'register' && role === 'hotel' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>होटल की Category चुनें *</Text>
            <View style={{flexDirection:'row', flexWrap:'wrap', gap:8}}>
              {['Hotel','Homestay','Lodge','Guest House','Resort','Tent / Camp','Bed & Breakfast (B&B)'].map(category => <Button key={category} compact selected={form.hotel_category === category} title={`${form.hotel_category === category ? '✓ ' : ''}${category}`} color={form.hotel_category === category ? GREEN : '#173B8F'} onPress={() => update('hotel_category',category)} />)}
            </View>
            <Text style={styles.cardSub}>Owner की निजी Aadhaar और Live Photo होटल जमा होने के बाद Private Hotel Documents में अपलोड करें। ये Customer को नहीं दिखते। Devbhoomi Safar की मंजूरी के बाद ही होटल ग्राहकों को दिखाई देगा।</Text>
          </View> : null}
          {page === 'register' && role === 'vehicle_owner' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardSub}>{lang === 'hi' ? 'वाहन के पंजीकृत मालिक के रूप में अपना विवरण जमा करें। यदि वाहन आप स्वयं चलाते हैं, तो Driver Registration भी अलग से पूरा करें। यदि ड्राइवर अलग है, तो Devbhoomi Safar वाहन को उस मालिक के खाते से लिंक करेगा।' : 'Register yourself as the vehicle owner. If you also drive, complete Driver Registration separately. If the driver is a different person, Devbhoomi Safar will link the vehicle to your owner account.'}</Text></View> : null}
          {page === 'addVehicle' && role === 'driver' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Vehicle Category चुनें</Text>
            <Text style={styles.cardSub}>सही प्रकार चुनें। Scooter/Bike केवल Local rides के लिए हैं; Outstation Personal और Sharing में केवल Car/Taxi मान्य हैं। Devbhoomi Safar की जाँच पूरी होने तक वाहन की मंजूरी बाकी रहेगी।</Text>
            <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8 }}>
              {[['scooter','Scooter'],['bike','Bike'],['auto','Auto'],['max_bolero','Max / Bolero'],['sedan','Sedan'],['suv_muv','SUV / MUV (Innova / Crysta)'],['seven_seater','7 Seater'],['tempo_traveller','Tempo Traveller']].map(([value,title]) => <Button key={value} compact selected={form.vehicle === value} title={form.vehicle === value ? `✓ ${title}` : title} color={form.vehicle === value ? GREEN : '#173B8F'} onPress={() => update('vehicle',value)} />)}
            </View>
            <Text style={styles.cardSub}>{lang === 'hi' ? 'किराया ड्राइवर नहीं भरेगा। वाहन की RTO श्रेणी और AC/Non-AC स्थिति Devbhoomi Safar जाँचकर तय करेगा; किराया Devbhoomi Safar की दर सूची से निकलेगा।' : 'Devbhoomi Safar RTO श्रेणी और AC/Non-AC की पुष्टि करेगा; ड्राइवर किराया नहीं भरता।'}</Text>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'ईंधन का प्रकार' : 'Fuel Type'}</Text>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{[['petrol','Petrol'],['diesel','Diesel'],['electric','Electric']].map(([v,l])=><Button key={v} compact selected={form.fuel_type===v} title={form.fuel_type===v?`✓ ${l}`:l} color={form.fuel_type===v?ORANGE:GREEN} onPress={()=>update('fuel_type',v)}/>)}</View>
            <Text style={styles.cardSub}>{lang==='hi'?'सुविधाएँ कॉमा लगाकर लिखें, जैसे AC, GPS, luggage carrier':'Enter facilities separated by commas, e.g. AC, GPS, luggage carrier'}</Text>
            <Text style={styles.cardSub}>Taxi-only registration में वाहन आपके Driver खाते से लिंक होगा। वाहन की RC और अन्य दस्तावेज़ Devbhoomi Safar को जाँच के लिए भेजें।</Text>
            <Text style={styles.cardSub}>Registration Number उदाहरण: UK07AB1234 · Seats: 1–20</Text>
          </View> : null}
          {['local','personal'].includes(page) ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{page === 'local' ? (lang === 'hi' ? 'Pickup और Drop लोकेशन' : 'Pickup and Drop locations') : (lang === 'hi' ? 'यात्रा की जानकारी' : 'Trip details')}</Text>
            {page === 'local' ? <Text style={styles.cardSub}>{lang === 'hi' ? 'Pickup GPS से अपने-आप भरें या बदलें, Drop का स्थान चुनें और अभी उपलब्ध वाहन बुक करें। Local Taxi तुरंत बुकिंग के लिए है; इसमें तारीख या समय चुनने की जरूरत नहीं है।' : 'Use GPS for pickup, choose a drop location, and book an available vehicle now. Local Taxi is an immediate booking service; no date or time selection is needed.'}</Text> : null}
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'कौन-सा वाहन चाहिए?' : 'Choose your vehicle'}</Text>
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', gap: 10 }}>
              {(page === 'local'
                ? [
                    ['scooter', 'स्कूटर', 'Scooter', require('./assets/vehicle3d/scooter.png')],
                    ['bike', 'बाइक', 'Bike', require('./assets/vehicle3d/bike.png')],
                    ['car', 'कार', 'Car', require('./assets/vehicle3d/car.png')],
                    ['auto', 'ऑटो', 'Auto', require('./assets/vehicle3d/auto.png')]
                  ]
                : [
                    ['max_bolero', 'मैक्स / बोलेरो', 'Max / Bolero', require('./assets/vehicle3d/bolero.png')],
                    ['sedan', 'सेडान', 'Sedan', require('./assets/vehicle3d/sharing_car.png')],
                    ['suv_muv', 'SUV / MUV', 'SUV / MUV', require('./assets/vehicle3d/suv.png')],
                    ['seven_seater', '7 सीटर', '7 Seater', require('./assets/vehicle3d/ertiga.png')],
                    ['tempo_traveller', 'टेम्पो ट्रैवलर', 'Tempo Traveller', require('./assets/vehicle3d/tempo_traveller.png')]
                  ]
              ).map(([value, hiTitle, enTitle, vehicleImage]) => {
                const selected = form.vehicle === value;
                return <TouchableOpacity key={value} activeOpacity={0.88} onPress={() => update('vehicle', value)}
                  style={{ width: page === 'local' ? '48%' : '48%', minHeight: page === 'personal' ? 184 : 170, borderRadius: 22, padding: 10, backgroundColor: selected ? '#FFF0DE' : '#EAF5FF', borderWidth: selected ? 3 : 1.5, borderColor: selected ? ORANGE : '#A9D7F5', elevation: selected ? 9 : 5, shadowColor: '#174A80', shadowOpacity: 0.20, shadowRadius: 9, shadowOffset: {width:0,height:4}, alignItems:'center', justifyContent:'space-between' }}>
                  {selected ? <View style={{position:'absolute',right:8,top:7,zIndex:2,backgroundColor:ORANGE,borderRadius:20,width:27,height:27,alignItems:'center',justifyContent:'center'}}><Text style={{color:'#FFF',fontWeight:'900'}}>✓</Text></View> : null}
                  <Image source={vehicleImage} resizeMode="contain" style={{width:'100%',height:page === 'personal' ? 122 : 108,borderRadius:14}} />
                  <Text style={{color:DARK,fontSize:17,fontWeight:'900',textAlign:'center',marginTop:5}}>{lang === 'hi' ? hiTitle : enTitle}</Text>

                </TouchableOpacity>;
              })}
            </View>
            {page === 'local' && form.vehicle === 'car' ? <View style={{ marginTop: 12, padding: 12, borderRadius: 18, backgroundColor: '#F4F9FF', borderWidth: 1.5, borderColor: '#A9D7F5' }}>
              <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'कौन-सी कार चाहिए?' : 'Choose car category'}</Text>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', gap: 8 }}>
                {[
                  ['sedan', 'सेडान', 'Sedan', require('./assets/vehicle3d/sharing_car.png')],
                  ['suv_muv', 'SUV / MUV', 'SUV / MUV', require('./assets/vehicle3d/suv.png')],
                  ['max_bolero', 'मैक्स / बोलेरो', 'Max / Bolero', require('./assets/vehicle3d/bolero.png')],
                  ['seven_seater', '7 सीटर', '7 Seater', require('./assets/vehicle3d/ertiga.png')],
                  ['innova_crysta', 'इनोवा क्रिस्टा', 'Innova Crysta', require('./assets/vehicle3d/suv.png')]
                ].map(([value, hiTitle, enTitle, vehicleImage]) => {
                  const selected = form.vehicle === value;
                  return <TouchableOpacity key={value} activeOpacity={0.88} onPress={() => update('vehicle', value)}
                    style={{ width: '48%', minHeight: 126, borderRadius: 16, padding: 8, backgroundColor: selected ? '#FFF0DE' : '#EAF5FF', borderWidth: selected ? 3 : 1.5, borderColor: selected ? ORANGE : '#A9D7F5', alignItems: 'center', justifyContent: 'space-between' }}>
                    <Image source={vehicleImage} resizeMode="contain" style={{ width: '100%', height: 78 }} />
                    <Text style={{ color: DARK, fontSize: 15, fontWeight: '900', textAlign: 'center' }}>{lang === 'hi' ? hiTitle : enTitle}</Text>
                    {selected ? <Text style={{ color: ORANGE, fontWeight: '900' }}>✓</Text> : null}
                  </TouchableOpacity>;
                })}
              </View>
            </View> : null}
            <Button title={lang === 'hi' ? 'मेरी वर्तमान Location Pickup में भरें' : 'Use my current location as pickup'} onPress={() => runBusy(async () => {
              const revision=++pickupRequestRevision.current;
              const location = await getCurrentPickupAddress();
              if(revision!==pickupRequestRevision.current)return;
              setForm(old => revision!==pickupRequestRevision.current?old:({ ...old, ...clearTaxiRouteSnapshot, pickup: location.address, pickup_latitude: String(location.latitude), pickup_longitude: String(location.longitude), pickup_place_id:'' }));
              Alert.alert(lang === 'hi' ? 'GPS Location मिल गई' : 'GPS location found', `${location.address}${location.accuracyMeters ? `\nAccuracy: लगभग ${Math.round(location.accuracyMeters)} मीटर` : ''}`);
            })} />
            {taxiFarePreview || taxiFarePreviewStatus ? <View style={[styles.record, { marginTop: 10, borderColor: '#B8CBE7' }]}>
              <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'बुकिंग से पहले अनुमानित किराया' : 'Estimated fare before booking'}</Text>
              {taxiFarePreview?.round_trip ? <Text style={styles.cardSub}>{lang==='hi'?'जाने का किराया':'Outbound fare'}: ₹{Number(taxiFarePreview.round_trip.outbound_fare).toFixed(2)} · {lang==='hi'?'वापसी का किराया':'Return fare'}: ₹{Number(taxiFarePreview.round_trip.return_fare).toFixed(2)}</Text>:null}
              {taxiFarePreview?.total_fare != null ? <Text style={styles.cardTitle}>Final Payable: ₹{Number(taxiFarePreview.total_fare).toFixed(2)}</Text> : null}
              {taxiFarePreview?.total_fare != null ? <Text style={styles.cardSub}>Original Fare: ₹{Number(taxiFarePreview.original_fare ?? taxiFarePreview.total_fare).toFixed(2)} · Discount: {Number(taxiFarePreview.discount_percent || 0)}% (₹{Number(taxiFarePreview.discount_amount || 0).toFixed(2)}) · Final Payable: ₹{Number(taxiFarePreview.total_fare).toFixed(2)}</Text> : null}
              {taxiFarePreview ? <Text style={styles.cardSub}>{page === 'personal' ? (lang === 'hi' ? `ड्राइवर Pickup से ${Number(taxiFarePreview.driver_distance_km || 0).toFixed(1)} km दूर · ${taxiFarePreview.terrain === 'hilly' ? 'पहाड़ी' : 'मैदानी'} दर ₹${Number(taxiFarePreview.rate_per_km || 0).toFixed(2)}/km · Route ${Number(taxiFarePreview.route_distance_km || form.distance_km).toFixed(1)} km` : `Driver ${Number(taxiFarePreview.driver_distance_km || 0).toFixed(1)} km from Pickup · ${taxiFarePreview.terrain} rate ₹${Number(taxiFarePreview.rate_per_km || 0).toFixed(2)}/km · Route ${Number(taxiFarePreview.route_distance_km || form.distance_km).toFixed(1)} km`) : (lang === 'hi' ? `दूरी ${Number(taxiFarePreview.distance_km || form.distance_km).toFixed(1)} km · बेस ₹${Number(taxiFarePreview.base_fare || 0).toFixed(2)} · दूरी शुल्क ₹${Number(taxiFarePreview.distance_charge || 0).toFixed(2)}${taxiFarePreview.night_applied ? ' · रात्रि शुल्क शामिल' : ''}` : `Distance ${Number(taxiFarePreview.distance_km || form.distance_km).toFixed(1)} km · Base ₹${Number(taxiFarePreview.base_fare || 0).toFixed(2)} · Distance charge ₹${Number(taxiFarePreview.distance_charge || 0).toFixed(2)}${taxiFarePreview.night_applied ? ' · Night charge included' : ''}`)}</Text> : null}
               {Number(taxiFarePreview?.personal_booking_charge || 0) > 0 ? <Text style={styles.cardSub}>{lang === 'hi' ? `Personal Booking अतिरिक्त चार्ज: ₹${Number(taxiFarePreview.personal_booking_charge).toFixed(2)}` : `Personal booking charge: ₹${Number(taxiFarePreview.personal_booking_charge).toFixed(2)}`}</Text> : null}
              {taxiFarePreviewStatus ? <Text style={styles.cardSub}>{taxiFarePreviewStatus}</Text> : null}
              <Text style={styles.cardSub}>{lang === 'hi' ? 'यह सर्वर से मिला अनुमान है। अंतिम किराया बुकिंग के समय दोबारा जाँचा जाएगा।' : 'This is a server estimate. The final fare is checked again when booking.'}</Text>
            </View> : null}
            <Text style={styles.cardSub}>{autoRouteStatus || (lang === 'hi' ? 'Pickup और Drop भरने पर Route अपने-आप निकलेगा।' : 'The route will be calculated automatically after Pickup and Drop are entered.')}</Text>
            {mapRoutePoints.length > 1 && mapRouteCenter ? <View style={{ marginTop: 12, marginBottom: 8, borderRadius: 14, overflow: 'hidden', borderWidth: 1, borderColor: '#DCE7EF' }}>
              <Text style={[styles.sectionTitle, { paddingHorizontal: 10, paddingTop: 8 }]}>{lang === 'hi' ? 'सड़क के अनुसार आपका Route' : 'Your road route'}</Text>
              {Platform.OS === 'android' ? <MapView
                key={`${form.route_provider || 'route'}-${form.pickup || ''}-${form.drop || ''}-${mapRoutePoints.length}-${form.distance_km || ''}-${form.route_updated_at || ''}`}
                provider={PROVIDER_GOOGLE}
                style={{ width: '100%', height: 260 }}
                initialRegion={{ latitude: mapRouteCenter.latitude, longitude: mapRouteCenter.longitude, latitudeDelta: Math.max(0.02, mapRouteSpan * 1.6), longitudeDelta: Math.max(0.02, mapRouteSpan * 1.6) }}
                mapType="standard"
                loadingEnabled
                toolbarEnabled={false}
                moveOnMarkerPress={false}
                showsCompass
                zoomEnabled
                scrollEnabled
              >
                {mapRouteMarkers.map(marker => <Marker key={marker.id} coordinate={marker.coordinates} title={marker.title} description={marker.snippet} pinColor={marker.id === 'pickup' ? '#16834A' : marker.id === 'drop' ? '#B3261E' : '#E49A18'} />)}
                <Polyline coordinates={mapRoutePoints} strokeColor="#2458C6" strokeWidth={6} lineCap="round" lineJoin="round" />
              </MapView> : <Text style={[styles.cardSub, { padding: 12 }]}>{lang === 'hi' ? 'अभी यह Map Android ऐप में उपलब्ध है।' : 'This map is currently available in the Android app.'}</Text>}
              <Text style={[styles.cardSub, { paddingHorizontal: 10, paddingBottom: 10 }]}>{lang === 'hi' ? `${mapRouteMarkers.length} लोकेशन · ${Number(form.distance_km || 0).toFixed(1)} km · ${form.route_provider === 'openrouteservice' ? 'OpenRouteService' : 'Google Routes'} से मिला सड़क मार्ग` : `${mapRouteMarkers.length} locations · ${Number(form.distance_km || 0).toFixed(1)} km · Road route from ${form.route_provider === 'openrouteservice' ? 'OpenRouteService' : 'Google Routes'}`}</Text>
            </View> : null}
            {form.route_provider === 'google_maps' ? <Button title={lang === 'hi' ? 'Google Maps में Route खोलें' : 'Open route in Google Maps'} color='#16834A' onPress={() => { const origin = encodeURIComponent(form.pickup || ''); const destination = encodeURIComponent(form.drop || ''); const waypoints = (form.stops || []).filter(x => String(x.address || '').trim()).map(x => encodeURIComponent(x.address)).join('%7C'); const url = `https://www.google.com/maps/dir/?api=1&origin=${origin}&destination=${destination}&travelmode=driving${waypoints ? `&waypoints=${waypoints}` : ''}`; Linking.openURL(url).catch(() => Alert.alert('Google Maps', 'Google Maps link नहीं खुल सका।')); }} /> : null}
          </View> : null}
          {page === 'tourBooking' && selectedTourPackage ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{selectedTourPackage.title}</Text>
            {selectedTourPackage.description ? <Text style={styles.cardSub}>{selectedTourPackage.description}</Text> : null}
            <Text style={styles.cardSub}>वयस्क: ₹{tourAdultRate} × {tourAdults} · बच्चे: ₹{tourChildRate} × {tourChildren}</Text>
            <Text style={styles.cardTitle}>कुल अनुमानित पैकेज राशि: ₹{tourTotal.toFixed(2)}</Text>
            <Text style={styles.cardSub}>अंतिम राशि बुकिंग के समय server पर तय होगी।</Text>
          </View> : null}
          {(page === 'availability' || page === 'hotelLocation') && ownedHotels.map(h => <View key={h.id}>
            <Card title={h.name} subtitle={hotelSubtitle(h,lang)} icon="🏨" onPress={() => { if (page === 'hotelLocation') setForm({ hotel_id: h.id, address: h.address || '', address_latitude: h.latitude == null ? '' : String(h.latitude), address_longitude: h.longitude == null ? '' : String(h.longitude), address_place_id: h.place_id || '' }); else update('hotel_id', h.id); }} />
            {page === 'availability' && (h.hotel_rooms || []).map(r => <Card key={r.id} title={`${r.room_type} · ${r.total_inventory} rooms`} subtitle={`₹${r.price_per_night}/रात`} icon="🛏️" onPress={() => update('room_id', r.id)} />)}
          </View>)}
          {page === 'publishPersonalRoute' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>Personal Outstation Route / Departure</Text><Text style={styles.cardSub}>यह Sharing Trip से अलग है। अपनी गाड़ी का verified Pickup, Drop और जाने का समय डालें। Route की दूरी और अवधि Maps से जाँची जाएगी।</Text></View> : null}
          {page === 'publishPersonalRoute' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>मेरे घोषित Route / My Routes</Text>{(roleItems || []).filter(route => route && route.id).map(route => <View key={route.id} style={{paddingVertical:8,borderBottomWidth:1,borderBottomColor:'#D8E5EF'}}><Text style={styles.cardSub}>{route.pickup} → {route.drop_location}</Text><Text style={styles.cardSub}>Departure: {new Date(route.departure_at).toLocaleString()} · {route.distance_km} km · {route.active ? 'Active' : 'Reserved / Inactive'}</Text>{route.active ? <Button title='इस Route को बंद करें' color='#B3261E' onPress={() => runBusy(async () => { await deactivateMyPersonalOutstationRoute(route.id); setRoleItems(await getMyPersonalOutstationRoutes() || []); })} /> : null}</View>)}{!(roleItems || []).some(route => route && route.id) ? <Text style={styles.cardSub}>अभी कोई Route प्रकाशित नहीं है।</Text> : null}</View> : null}
          {page === 'publishPersonalRoute' && ownedVehicles.filter(v => v.active && v.verification_status === 'approved' && v.rc_capacity_verified === true && !['bike','scooter','auto'].includes(String(v.category || '').toLowerCase())).map(v => <Card key={v.id} title={`${form.vehicle_id===v.id?"✓ ":""}${v.registration_number} · ${v.category}`} subtitle={`RC verified capacity: ${v.rc_passenger_capacity || v.seats}`} icon="🚙" onPress={() => update('vehicle_id',v.id)} />)}
          {page==='fares'&&role==='admin'&&String(form.vehicle_category||'').startsWith('personal_')?<TextInput style={styles.input} fieldTitle={lang==='hi'?'Personal booking शुल्क (₹)':'Personal booking charge (₹)'} value={String(form.personal_booking_charge??'0')} keyboardType="decimal-pad" onChangeText={v=>update('personal_booking_charge',v)} placeholder="0" placeholderTextColor={FORM_HINT_COLOR}/>:null}
          {page === 'publishTrip' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>अपना Pickup और Drop खुद लिखें</Text>
            <Text style={styles.cardSub}>कोई fixed गाँव, कस्बा या locality list नहीं है। Pickup और Drop दोनों में गाँव/कस्बे/पते का नाम खुद लिखें; Google Maps के सुझाव में सही जगह चुनकर पुष्टि करें। सुझाव न दिखे तो नाम थोड़ा बदलकर खोजें। पुष्टि के बिना Trip प्रकाशित नहीं होगी।</Text>
            <Text style={styles.cardSub}>Platform की मौजूदा driver-approval/Service Area authorization जाँच backend में बनी रहेगी; यह सूची ग्राहक के सामने route चुनने के लिए नहीं दिखाई जाएगी।</Text>
          </View> : null}
          {page === 'publishTrip' && ownedVehicles.filter(v => v.active && v.verification_status === 'approved' && ['max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'].includes(String(v.category || '').toLowerCase())).map(v => <Card key={v.id} title={`${form.vehicle_id===v.id?"✓ ":""}${v.registration_number} · ${v.category}`} subtitle={`RC Passenger Capacity: ${v.seats} · यात्रा की सीटें Devbhoomi Safar से स्वीकृत सीट व्यवस्था के अनुसार तय होंगी`} icon="🚐" onPress={() => update('vehicle_id', v.id)} />)}
          {page === 'publishTrip' && !ownedVehicles.some(v => v.active && v.verification_status === 'approved' && ['max_bolero','sedan','suv_muv','seven_seater','tempo_traveller'].includes(String(v.category || '').toLowerCase())) ? <Text style={styles.cardSub}>Sharing Trip प्रकाशित करने के लिए Approved Max / Bolero, Sedan, SUV / MUV, 7 Seater या Tempo Traveller जरूरी है।</Text> : null}
          {page === 'ads' && role === 'admin' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>विज्ञापन फोटो (10:3 बैनर)</Text>
            <Button title={selectedAdImage ? 'दूसरी फोटो चुनें' : 'Gallery से बैनर फोटो चुनें'} onPress={chooseAdminAdImage} color="#4267A5" />
            {adPreviewItems(selectedAdMedia,selectedAdImage?.uri).length ? <AdvertisementPreview items={adPreviewItems(selectedAdMedia,selectedAdImage?.uri)} caption={form.message||''} lang={lang} emergencyActive={Boolean(localEmergency.active)}/> : (form.image_path ? <Text style={styles.cardSub}>मौजूदा Image Path: {form.image_path}</Text> : <Text style={styles.cardSub}>JPG / PNG / WEBP / GIF · Video अधिकतम 20 सेकंड · PDF / DOC / TXT / Audio</Text>)}
            <Text style={styles.cardSub}>चुनी गई media files: {selectedAdMedia.length} · Video सीमा: 20 सेकंड</Text>
          </View> : null}
          {page === 'fares' && role === 'admin' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>1. क्षेत्र का प्रकार चुनें</Text>
            <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8 }}>
              <Button title={form.area_type === 'hilly' ? '✓ Hilly / पहाड़ी' : 'Hilly / पहाड़ी'} color={form.area_type === 'hilly' ? GREEN : '#173B8F'} onPress={() => update('area_type','hilly')} />
              <Button title={form.area_type === 'plain' ? '✓ Plain / मैदानी' : 'Plain / मैदानी'} color={form.area_type === 'plain' ? GREEN : '#173B8F'} onPress={() => update('area_type','plain')} />
            </View>
            <Text style={styles.cardSub}>यह Rule केवल चुने गए terrain के लिए लागू होगा। पहले Service Areas में terrain सही सेट होना जरूरी है।</Text>
            <Text style={styles.cardTitle}>2. Admin Fare Category / Admin द्वारा स्वीकृत Fare Class</Text>
            <View style={{ flexDirection:'row', flexWrap:'wrap', gap:8 }}>
              {[...MODE_FARE_KEYS,'scooter','bike','auto','sadharan_non_ac','sadharan_ac','deluxe_non_ac','deluxe_ac','luxury_non_ac','super_luxury_non_ac'].map(category => <Button key={category} title={(form.vehicle_category === category ? '✓ ' : '') + ({scooter:'Scooter',bike:'Bike',auto:'Auto',sadharan_non_ac:'साधारण Non-AC',sadharan_ac:'साधारण AC',deluxe_non_ac:'Deluxe Non-AC',deluxe_ac:'Deluxe AC',luxury_non_ac:'Luxury Non-AC',super_luxury_non_ac:'Super Luxury Non-AC'}[category] || modeFareLabel(category))} color={form.vehicle_category === category ? GREEN : '#173B8F'} onPress={() => update('vehicle_category',category)} />)}
            </View>
            <Text style={styles.cardSub}>Sharing और Personal की प्रकाशित गाड़ी-श्रेणी दरें अलग हैं। पुराने RTO वर्ग Local के लिए सुरक्षित हैं। Local Pickup के Hilly/Plain terrain के अनुसार दर चुनी जाएगी। Scooter/Bike/Auto के अपने Admin Fare Rules अलग रहेंगे। Innova Crysta की Local मांग approved SUV-MUV Vehicle से match होगी।</Text>
          </View> : null}
          {page === 'publishTrip' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardSub}>यात्री सीटों की संख्या Devbhoomi Safar द्वारा स्वीकृत वास्तविक Physical Seat Layout से server अपने-आप तय करेगा। यह संख्या RC passenger capacity से अधिक नहीं हो सकती। Driver client से सीट संख्या बदलकर सीमा पार नहीं कर सकता। कुल किराया अपने-आप निकलेगा: सर्वर द्वारा सत्यापित दूरी × प्रकाशित मैदानी/पहाड़ी दर, लागू न्यूनतम और छूट सहित। उदाहरण: RC capacity 9 हो लेकिन Devbhoomi Safar ने सुरक्षित रूप से 6 वास्तविक passenger seats approve की हों, तो Trip में 6 सीटें ही बनेंगी।</Text></View> : null}
          {premiumActive ? <>{formSections.map(section => { const sectionFields=remainingFields.filter(field=>section.keys.includes(field)); return sectionFields.length ? <View key={section.en} style={premiumLayout.formGroup}><Text style={premiumLayout.groupTitle}>{lang==='hi'?section.hi:section.en}</Text>{renderFields(sectionFields)}</View> : null; })}{remainingFields.some(field=>!groupedFields.includes(field)) ? <View style={premiumLayout.formGroup}>{renderFields(remainingFields.filter(field=>!groupedFields.includes(field)))}</View> : null}</> : renderFields(fields)}
          {page === 'parcel' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Scheduled Outstation Trip चुनें</Text>
            <Text style={styles.cardSub}>पार्सल उसी तय Outstation Trip में जाएगा। अलग से nearest driver matching नहीं होगी।</Text>
            <Button title={lang === 'hi' ? 'इस रूट की गाड़ियाँ खोजें' : 'Search trips for this route'} color="#2458C6" onPress={() => runBusy(async () => {
              const from = String(form.pickup || '').trim().toLowerCase();
              const to = String(form.drop || '').trim().toLowerCase();
              if (!from || !to || !form.date) throw new Error('पहले Pickup, Drop और यात्रा की तारीख भरें।');
              const trips = await getAvailableSharedTrips();
              const matching = (trips || []).filter(trip => {
                const departure = new Date(trip.departure_at);
                const tripDate = `${departure.getFullYear()}-${String(departure.getMonth()+1).padStart(2,'0')}-${String(departure.getDate()).padStart(2,'0')}`;
                return departure.getTime() > Date.now() &&
                  String(trip.pickup || '').trim().toLowerCase() === from &&
                  String(trip.drop_location || '').trim().toLowerCase() === to &&
                  tripDate === form.date;
              });
              setRemoteItems(matching);
              setForm(old => ({ ...old, shared_trip_id: '' }));
              if (!matching.length) Alert.alert('गाड़ी उपलब्ध नहीं', 'इस रूट और तारीख पर अभी कोई Scheduled Sharing Trip उपलब्ध नहीं है।');
            })} />
            {(remoteItems || []).filter(trip => {
              const departure = new Date(trip.departure_at);
              const tripDate = `${departure.getFullYear()}-${String(departure.getMonth()+1).padStart(2,'0')}-${String(departure.getDate()).padStart(2,'0')}`;
              return departure.getTime() > Date.now() &&
                String(trip.pickup || '').trim().toLowerCase() === String(form.pickup || '').trim().toLowerCase() &&
                String(trip.drop_location || '').trim().toLowerCase() === String(form.drop || '').trim().toLowerCase() &&
                tripDate === form.date;
            }).map(trip => <Card key={`parcel-${trip.id}`} title={`${trip.pickup} → ${trip.drop_location}`} subtitle={`${new Date(trip.departure_at).toLocaleString()} · खाली सीट ${trip.available_seats}`} icon="🚐" onPress={() => { setForm(old => ({ ...old, shared_trip_id: trip.id, pickup: trip.pickup, drop: trip.drop_location, date: (() => { const d = new Date(trip.departure_at); return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`; })() })); }} />)}
            {form.shared_trip_id ? <Text style={styles.cardSub}>चुनी गई Trip ID: {form.shared_trip_id}</Text> : <Text style={styles.cardSub}>पहले ऊपर से एक Scheduled Trip चुनें।</Text>}
            <Text style={styles.cardSub}>Devbhoomi Safar से किराया और मंजूरी मिलने के बाद ही आपका पार्सल आगे बढ़ेगा। पिकअप और डिलीवरी OTP की सेवा अभी परीक्षण में है। लाइव ट्रैकिंग अभी उपलब्ध नहीं है।</Text>
            <Text style={styles.cardTitle}>{lang === 'hi' ? 'पार्सल की फोटो (वैकल्पिक)' : 'Parcel photo (optional)'}</Text>
            <Text style={styles.cardSub}>{lang === 'hi' ? 'फोटो Private Storage में सुरक्षित रहेगी। JPG / PNG / WEBP · अधिकतम 5 MB।' : 'Stored securely in private storage. JPG / PNG / WEBP · max 5 MB.'}</Text>
            <Button title={selectedParcelPhoto ? (lang === 'hi' ? 'दूसरी फोटो चुनें' : 'Choose another photo') : (lang === 'hi' ? 'Gallery से पार्सल फोटो चुनें' : 'Choose parcel photo')} color="#4267A5" onPress={async () => {
              const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
              if (!permission.granted) { Alert.alert(lang === 'hi' ? 'अनुमति जरूरी' : 'Permission required', lang === 'hi' ? 'फोटो चुनने के लिए Gallery की अनुमति दें।' : 'Allow gallery access to select a photo.'); return; }
              const picked = await ImagePicker.launchImageLibraryAsync({ mediaTypes:['images'], allowsEditing:true, quality:0.8 });
              if (!picked.canceled && picked.assets?.[0]) setSelectedParcelPhoto(picked.assets[0]);
            }} />
            {selectedParcelPhoto ? <View><Image source={{uri:selectedParcelPhoto.uri}} style={{width:'100%',height:150,borderRadius:10}} resizeMode="cover" /><Button title={lang === 'hi' ? 'फोटो हटाएँ' : 'Remove photo'} color="#777" onPress={() => setSelectedParcelPhoto(null)} /></View> : null}
          </View> : null}
          {page === 'fares' && role === 'admin' ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>Fare Components (₹)</Text><Text style={styles.cardSub}>Base Fare = शुरुआती किराया · Minimum Fare = न्यूनतम कुल किराया सीमा · Per KM = प्रति किलोमीटर · Waiting = प्रतीक्षा दर · Night = रात्रि शुल्क · Discount % = ग्राहक को मिलने वाली Admin-निर्धारित छूट (0–100%)। ग्राहक को Original Fare, Discount और Final Payable दिखेगा।</Text><TouchableOpacity style={[styles.card, role === 'admin' && { borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]} onPress={() => setForm(old => ({ ...old, active:old.active === false ? true : false }))}><Text style={styles.cardTitle}>Fare Rule स्थिति: {form.active === false ? 'Inactive' : 'Active'}</Text><Text style={styles.cardSub}>Active नियम ही नई Taxi Fare Quote में इस्तेमाल होगा। Active करने पर उसी terrain और vehicle category का पुराना Active Rule अपने-आप inactive होगा।</Text></TouchableOpacity></View> : null}
          <Button title={role==='driver' && page==='addVehicle'?(lang==='hi'?'वाहन सेव करें और दस्तावेज़ जोड़ें':'Save vehicle and add documents'):t.submit} onPress={submit} />
        </>
      );
    }

    if (page === 'history') {
      return (
        <>
          <Button title={lang === 'hi' ? 'मेरी ऑनलाइन बुकिंग लोड करें' : 'Load my bookings'} onPress={loadHistory} />
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{t.status}</Text>
          {remoteItems.length === 0 ? <Text style={styles.empty}>अभी कोई ऑनलाइन रिकॉर्ड नहीं मिला।</Text> :
            remoteItems.map((r, i) => <View key={`${r._kind}-${r.id || i}`} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
              <Text style={styles.cardTitle}>{r._kind} · {r.status || r.booking_status || '—'}</Text>
              <Text style={styles.cardSub}>{r.pickup || r.package_title || r.hotel_name || r.hotel_id || ''} {r.drop_location || ''}</Text>
              {r._kind === 'Taxi' ? <>
                <Text style={styles.cardSub}>{r.pickup || '—'} → {r.drop_location || '—'}</Text>
                <Text style={styles.cardSub}>समय: {r.scheduled_at ? new Date(r.scheduled_at).toLocaleString() : '—'} · वाहन: {r.vehicle_category || '—'}</Text>
                {r.fare_snapshot?.round_trip?<Text style={styles.cardSub}>{lang==='hi'?'आना-जाना':'Round Trip'} · {lang==='hi'?'वापसी':'Return'}: {new Date(r.fare_snapshot.round_trip.return_at).toLocaleString()} · ₹{Number(r.fare_snapshot.round_trip.outbound_fare).toFixed(2)} + ₹{Number(r.fare_snapshot.round_trip.return_fare).toFixed(2)}</Text>:null}
                {r.actual_driver_snapshot?.full_name?<View style={styles.infoBox}>
                  <Text style={styles.cardTitle}>{lang==='hi'?'यात्रा के लिए आपका ड्राइवर':'Your assigned driver'}: {r.actual_driver_snapshot.full_name}</Text>
                  <Text style={styles.cardSub}>{lang==='hi'?'गाड़ी नंबर':'Vehicle number'}: {r.actual_driver_snapshot.registration_number||'—'}</Text>
                  {r.actual_driver_snapshot.is_replacement?<Text style={styles.cardSub}>{lang==='hi'?'Devbhoomi Safar द्वारा सत्यापित बदली ड्राइवर':'Replacement driver verified by Devbhoomi Safar'}</Text>:null}
                </View>:null}
                <Text style={styles.cardSub}>Final Payable / किराया: {r.fare_quote != null ? `₹${r.fare_quote}` : '—'} · {r.driver_id ? 'Driver assigned' : 'अभी Driver आवंटित नहीं'}</Text>
                {(r.fare_snapshot?.final_driver_quote?.original_fare ?? r.fare_snapshot?.original_fare) != null ? <Text style={styles.cardSub}>Original Fare: ₹{Number(r.fare_snapshot?.final_driver_quote?.original_fare ?? r.fare_snapshot?.original_fare).toFixed(2)} · Discount: {Number(r.fare_snapshot?.final_driver_quote?.discount_percent ?? r.fare_snapshot?.discount_percent ?? 0)}% (₹{Number(r.fare_snapshot?.final_driver_quote?.discount_amount ?? r.fare_snapshot?.discount_amount ?? 0).toFixed(2)}) · Final Payable: ₹{Number(r.fare_quote || 0).toFixed(2)}</Text> : null}
                {r.booking_type==='local' && r.fare_snapshot?.pending_driver_quote ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
                  <Text style={styles.cardTitle}>Driver के वास्तविक RTO Fare की मंजूरी जरूरी है</Text>
                  <Text style={styles.cardSub}>वाहन का Devbhoomi Safar द्वारा स्वीकृत RTO वर्ग: {r.fare_snapshot.pending_driver_quote.rto_fare_category || '—'} · AC Type: {r.fare_snapshot.pending_driver_quote.ac_type || '—'} · क्षेत्र: {r.fare_snapshot.pending_driver_quote.terrain || '—'}</Text>
                  <Text style={styles.cardSub}>पहले अनुमानित किराया: ₹{Number(r.fare_quote || 0).toFixed(2)} · Driver का Original Fare: ₹{Number(r.fare_snapshot.pending_driver_quote.original_fare ?? r.fare_snapshot.pending_driver_quote.total_fare ?? 0).toFixed(2)} · Discount: {Number(r.fare_snapshot.pending_driver_quote.discount_percent || 0)}% (₹{Number(r.fare_snapshot.pending_driver_quote.discount_amount || 0).toFixed(2)}) · Final प्रस्ताव: ₹{Number(r.fare_snapshot.pending_driver_quote.total_fare || 0).toFixed(2)}</Text>
                  <Text style={styles.cardSub}>यह नया किराया स्वीकार करने पर ही Driver assign होगा। समय सीमा: {r.fare_snapshot.pending_driver_quote.expires_at ? new Date(r.fare_snapshot.pending_driver_quote.expires_at).toLocaleTimeString() : '—'}</Text>
                  <Button title="नया किराया स्वीकार करें" color={GREEN} onPress={() => runBusy(async() => { const answer=await respondToLocalTaxiFare(r.id,true); const rows=await getMyTaxiBookings(); const byId=new Map((rows||[]).map(item=>[item.id,{...item,_kind:'Taxi'}])); setRemoteItems(old=>old.map(item=>item._kind==='Taxi'?(byId.get(item.id)||item):item)); Alert.alert('Fare Confirmed',`अब आपका अंतिम किराया ₹${answer?.fare_quote ?? r.fare_snapshot.pending_driver_quote.total_fare} है।`); })} />
                  <Button title="नया किराया अस्वीकार करें" color="#B42318" onPress={() => runBusy(async() => { await respondToLocalTaxiFare(r.id,false); const rows=await getMyTaxiBookings(); const byId=new Map((rows||[]).map(item=>[item.id,{...item,_kind:'Taxi'}])); setRemoteItems(old=>old.map(item=>item._kind==='Taxi'?(byId.get(item.id)||item):item)); Alert.alert('अगला Driver खोजा जा रहा है','आपने नया किराया स्वीकार नहीं किया। अगला उपलब्ध Driver offer किया जाएगा।'); })} />
                </View> : null}
                {['accepted','driver_arriving'].includes(r.status) && r.driver_id ? <>
                  <Text style={styles.cardSub}>Driver के आने पर Ride शुरू करने के लिए अपना OTP बनाएँ। यह OTP केवल अपने assigned Driver को बताएँ। 5 मिनट तक मान्य रहेगा।</Text>
                  {form[`ride_customer_otp_${r.id}`] ? <Text style={[styles.cardTitle,{letterSpacing:5,fontSize:24,color:ORANGE}]}> {form[`ride_customer_otp_${r.id}`]} </Text> : null}
                  <Button title={form[`ride_customer_otp_${r.id}`] ? 'नया OTP बनाएँ' : 'Ride Start OTP बनाएँ'} color={ORANGE} onPress={()=>runBusy(async()=>{const generated=await generateTaxiRideStartOtp(r.id);setForm(old=>({...old,[`ride_customer_otp_${r.id}`]:generated.otp}));Alert.alert('Ride OTP तैयार है','यह OTP 5 मिनट तक मान्य है। इसे केवल अपने assigned Driver को बताएँ।');})}/>
                </> : null}
                {r.status === 'ongoing' ? <Text style={styles.cardSub}>सुरक्षित In-App Chat और Call सुविधा तैयार की जा रही है। मोबाइल नंबर साझा नहीं किया जाएगा।</Text> : null}
                {r.status === 'pending' && !r.driver_id ? <Button title={lang === 'hi' ? 'टैक्सी बुकिंग रद्द करें' : 'Cancel taxi booking'} color="#B42318" onPress={() => requestTaxiCancellation(r)} /> : null}
                {['accepted','driver_arriving','ongoing'].includes(r.status) && r.driver_id ? <>
                  <Button title={trackingBookingId === r.id ? (lang === 'hi' ? 'Live Tracking बंद करें' : 'Stop live tracking') : (lang === 'hi' ? 'Live Tracking शुरू करें' : 'Start live tracking')} onPress={() => { setTrackingBookingId(old => old === r.id ? null : r.id); setTrackingLocation(null); setTrackingLocationError(''); }} />
                  {trackingBookingId === r.id ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
                    <Text style={styles.cardTitle}>{lang === 'hi' ? 'Driver की Live Location' : 'Driver live location'}</Text>
                    <Text style={styles.cardSub}>{trackingLocation ? `${trackingLocation.is_stale ? '⚠ पुरानी Location' : '● ताज़ा Location'} · ${new Date(trackingLocation.updated_at).toLocaleTimeString()}` : (trackingLocationError || (lang === 'hi' ? 'Location प्राप्त हो रही है…' : 'Fetching location…'))}</Text>
                    {trackingLocation ? <>
                      {Platform.OS === 'android' ? <MapView provider={PROVIDER_GOOGLE} mapType="satellite" style={{width:'100%',height:230,borderRadius:14,marginVertical:8}} initialRegion={{latitude:Number(trackingLocation.latitude),longitude:Number(trackingLocation.longitude),latitudeDelta:0.012,longitudeDelta:0.012}} region={{latitude:Number(trackingLocation.latitude),longitude:Number(trackingLocation.longitude),latitudeDelta:0.012,longitudeDelta:0.012}}><Marker coordinate={{latitude:Number(trackingLocation.latitude),longitude:Number(trackingLocation.longitude)}} title="Taxi Driver" description="Live location" /></MapView> : null}
                      <Text style={styles.cardSub}>Latitude: {Number(trackingLocation.latitude).toFixed(6)} · Longitude: {Number(trackingLocation.longitude).toFixed(6)}</Text>
                      {trackingLocation.accuracy_meters != null ? <Text style={styles.cardSub}>GPS Accuracy: लगभग {Math.round(trackingLocation.accuracy_meters)} मीटर</Text> : null}
                      <Button title={lang === 'hi' ? 'नक्शे में खोलें' : 'Open in Maps'} onPress={() => Linking.openURL(`https://www.google.com/maps/search/?api=1&query=${trackingLocation.latitude},${trackingLocation.longitude}`)} />
                    </> : null}
                    <Text style={styles.cardSub}>{lang === 'hi' ? 'Location लगभग हर 10 सेकंड में अपडेट होगी।' : 'Location refreshes about every 10 seconds.'}</Text>
                  </View> : null}
                </> : null}
              </> : null}
              {r._kind === 'Sharing Taxi' ? <>
                <Text style={styles.cardSub}>{r.pickup} → {r.drop_location}</Text>
                <Text style={styles.cardSub}>Pickup Area: {r.pickup_district || '—'} · {r.pickup_locality || '—'}</Text>
                <Text style={styles.cardSub}>Departure: {r.departure_at ? new Date(r.departure_at).toLocaleString() : '—'} · Seats: {r.seats_booked} · {r.fare_locked_at ? 'Final Amount' : 'Provisional Amount'}: ₹{Number(r.amount || 0).toFixed(2)}</Text>
                <Text style={styles.cardSub}>Pickup: {r.pickup_option==='home'?'Home Pickup · '+(r.home_pickup_address||''):'Self Pickup'} · Advance ₹{Number(r.home_pickup_advance||0)} · {r.advance_payment_status||'not_required'} · Refund: {r.advance_refund_status||'—'} {Number(r.advance_refund_due||0)>0?`₹${r.advance_refund_due} due`:''}</Text>
                {r.booking_status==='confirmed' ? <Text style={styles.cardSub}>सुरक्षित In-App Chat और Call सुविधा तैयार की जा रही है। मोबाइल नंबर साझा नहीं किया जाएगा।</Text> : null}
                <Text style={styles.cardSub}>{lang === 'hi' ? 'बुकिंग स्थिति' : 'Booking status'}: {r.booking_status === 'confirmed' ? (lang === 'hi' ? 'पक्की' : 'Confirmed') : r.booking_status === 'cancelled' ? (lang === 'hi' ? 'रद्द' : 'Cancelled') : (r.booking_status || '—')}</Text>
                <Text style={styles.cardSub}>{lang === 'hi' ? 'यात्रा स्थिति' : 'Trip status'}: {r.trip_status === 'scheduled' ? (lang === 'hi' ? 'निर्धारित' : 'Scheduled') : r.trip_status === 'started' ? (lang === 'hi' ? 'यात्रा शुरू' : 'Started') : r.trip_status === 'completed' ? (lang === 'hi' ? 'पूरी' : 'Completed') : r.trip_status === 'cancelled' ? (lang === 'hi' ? 'रद्द' : 'Cancelled') : (r.trip_status || '—')}</Text>
                <View style={{marginTop:8,padding:10,borderRadius:10,backgroundColor:'#F4FAFF',borderWidth:1,borderColor:'#DCE7EF'}}>
                  <Text style={{color:ADMIN_DEEP,fontWeight:'900',fontSize:12}}>PASSENGER INSURANCE STATUS</Text>
                  {mySharingPassengerInsuranceRows.filter(passenger => passenger.booking_id === (r.booking_id || r.id)).map(passenger => {
                    const status = String(passenger.insurance_status || 'unknown').toLowerCase();
                    const label = status === 'issued' ? 'Policy Issued (provider confirmed)' : status === 'awaiting_provider' ? 'Provider integration pending' : status === 'submitted' ? 'Submitted to provider' : status === 'failed' ? 'Provider reported failure' : status === 'cancelled' ? 'Cancelled / not issued' : 'Status unavailable';
                    return <View key={passenger.passenger_id} style={{paddingVertical:6,borderBottomWidth:1,borderBottomColor:'#E3EBF1'}}>
                      <Text style={{color:ADMIN_DEEP,fontWeight:'800'}}>Seat {passenger.seat_code} · {passenger.full_name}</Text>
                      <Text style={styles.cardSub}>Insurance: {label}</Text>
                      <Text style={styles.cardSub}>Policy Reference: {passenger.policy_reference || 'अभी जारी नहीं'}{passenger.issued_at ? ' · Issued: '+new Date(passenger.issued_at).toLocaleString() : ''}</Text>
                    </View>;
                  })}
                  {!mySharingPassengerInsuranceRows.some(passenger => passenger.booking_id === (r.booking_id || r.id)) ? <Text style={styles.cardSub}>इस बुकिंग का passenger insurance record उपलब्ध नहीं है। पुरानी bookings में यह record नहीं होगा।</Text> : null}
                  <Text style={styles.cardSub}>Policy केवल insurer की वास्तविक पुष्टि और reference मिलने पर ही Issued दिखाई जाएगी।</Text>
                </View>
                {r.booking_status==='confirmed' && ['scheduled','started'].includes(r.trip_status) ? <Button title={trackingBookingId===r.trip_id?'Live Satellite Map Refresh':'Driver Live Satellite Map देखें'} onPress={()=>{setTrackingBookingId(r.trip_id);setTrackingLocation(null);setTrackingLocationError('');}}/> : null}
                {trackingBookingId===r.trip_id ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>Sharing Driver Live Location</Text><Text style={styles.cardSub}>{trackingLocation ? `${trackingLocation.is_stale?'⚠ पुरानी Location':'● ताज़ा Location'} · ${new Date(trackingLocation.updated_at).toLocaleTimeString()}` : (trackingLocationError || 'Live Location प्राप्त हो रही है…')}</Text>{trackingLocation && Platform.OS==='android' ? <MapView provider={PROVIDER_GOOGLE} mapType="satellite" style={{width:'100%',height:230,borderRadius:14,marginVertical:8}} region={{latitude:Number(trackingLocation.latitude),longitude:Number(trackingLocation.longitude),latitudeDelta:0.012,longitudeDelta:0.012}}><Marker coordinate={{latitude:Number(trackingLocation.latitude),longitude:Number(trackingLocation.longitude)}} title="Sharing Taxi Driver"/></MapView> : null}</View> : null}
                {sharingPublicLinkTripId===r.trip_id ? <Button title="Live Map Share बंद करें" color="#B42318" onPress={() => runBusy(async () => { await revokeSharingTripPublicLiveMapLink(r.trip_id); setSharingPublicLinkTripId(null); Alert.alert('Link बंद','अब पुराना WhatsApp link Location नहीं दिखाएगा।'); })}/> : <Button title="Live Trip Map WhatsApp पर Share करें" onPress={() => runBusy(async () => { const share = await createSharingTripPublicLiveMapLink(r.trip_id); setSharingPublicLinkTripId(r.trip_id); await Share.share({ message: 'Devbhoomi Safar Sharing Taxi Live Trip Map:\n' + share.link }); })}/>}
                {['confirmed','pending'].includes(r.booking_status) && r.trip_status === 'scheduled' ? <Button title={lang === 'hi' ? 'Sharing Taxi बुकिंग रद्द करें' : 'Cancel Sharing Taxi booking'} color="#B42318" onPress={() => requestSharingCancellation(r)} /> : null}
              </> : null}
              {r._kind === 'Hotel' ? <>
                <Text style={styles.cardSub}>Check-in: {r.check_in || '—'} · Check-out: {r.check_out || '—'}</Text>
                <Text style={styles.cardSub}>Guests: {r.guests || '—'} · Amount: {(r.total_amount??r.amount)!=null ? `₹${r.total_amount??r.amount}` : '—'}</Text>
                {r.booking_status === 'confirmed' && r.check_in === indiaDate() ? <>
                  <Text style={styles.cardSub}>आज Check-in के समय Customer App में OTP बनाएँ और इसे केवल अपने Hotel Owner को बताएँ। OTP 5 मिनट तक मान्य रहेगा।</Text>
                  {form[`hotel_checkin_customer_otp_${r.id}`] ? <Text style={[styles.cardTitle,{fontSize:24,letterSpacing:5,color:ORANGE}]}>{form[`hotel_checkin_customer_otp_${r.id}`]}</Text> : null}
                  <Button title={form[`hotel_checkin_customer_otp_${r.id}`] ? 'नया Check-in OTP बनाएँ' : 'Check-in OTP बनाएँ'} color={ORANGE} onPress={()=>runBusy(async()=>{const generated=await generateHotelCheckinOtp(r.id);setForm(old=>({...old,[`hotel_checkin_customer_otp_${r.id}`]:generated.otp}));Alert.alert('Check-in OTP तैयार है','इसे केवल Hotel Owner को बताएँ। यह 5 मिनट तक मान्य है।');})}/>
                </> : null}
                {(r.hotel_booking_items || []).map((item, itemIndex) => <Text key={item.id || itemIndex} style={styles.cardSub}>• {item.room_type || item.room_id} × {item.quantity || 1}</Text>)}
                <Text style={styles.cardSub}>{lang === 'hi' ? 'बुकिंग स्थिति' : 'Booking status'}: {r.booking_status || '—'} · {lang === 'hi' ? 'भुगतान स्थिति' : 'Payment status'}: {r.payment_status || '—'} · {lang === 'hi' ? 'भुगतान तरीका' : 'Payment method'}: {r.payment_method || '—'}</Text>
                {r.booking_status === 'pending' && r.payment_status === 'pending' ?
                  <Button title={lang === 'hi' ? 'होटल बुकिंग रद्द करें' : 'Cancel hotel booking'} color="#B42318" onPress={() => requestHotelCancellation(r)} /> : null}
                {['pending','confirmed'].includes(r.booking_status) ? <Button title="Hotel Owner से In-App Chat" onPress={() => runBusy(async () => {
                  const thread = await getOrCreateHotelBookingChat(r.id);
                  const threadId = typeof thread === 'string' ? thread : (thread?.id || thread?.thread_id);
                  if (!threadId) throw new Error('Chat thread ID प्राप्त नहीं हुई।');
                  const auth = await supabase.auth.getUser();
                  setHotelBookingChatSenderId(auth.data?.user?.id || null);
                  setHotelBookingChatThreadId(threadId);
                  setChatMessages(await getHotelBookingChatMessages(threadId) || []);
                  hotelBookingChatUnsub.current?.();
                  hotelBookingChatUnsub.current = await subscribeToHotelBookingChat(threadId, message => setChatMessages(old => old.some(x => x.id === message.id) ? old : [...old, message]));
                  go('hotelBookingChat');
                })} /> : null}
              </> : null}
              {r._kind==='Parcel'?<>
                {r.status==='pending'&&!r.assigned_driver_id?<Button title={lang==='hi'?'पार्सल बुकिंग रद्द करें':'Cancel parcel booking'} color="#B42318" onPress={()=>Alert.alert(lang==='hi'?'पार्सल बुकिंग रद्द करें?':'Cancel parcel booking?',lang==='hi'?'Driver आवंटित होने से पहले ही रद्द कर सकते हैं।':'You can cancel before driver assignment.',[{text:lang==='hi'?'नहीं':'Keep booking',style:'cancel'},{text:lang==='hi'?'हाँ, रद्द करें':'Yes, cancel',style:'destructive',onPress:()=>runBusy(async()=>{await cancelPendingParcelBooking(r.id);await refreshCustomerHistory();})}])}/>:null}
                <Text style={styles.cardSub}>{lang==='hi'?'भेजने वाला':'Sender'}: {r.parcel_details?.sender_name||'—'} · {lang==='hi'?'प्राप्तकर्ता':'Receiver'}: {r.parcel_details?.receiver_name||'—'}</Text>
                <Button title={lang==='hi'?'पार्सल OTP की जानकारी भेजें':'Share parcel OTP instructions'} onPress={()=>Share.share({message:lang==='hi'?'Devbhoomi Safar ऐप में पार्सल के लिए दर्ज अपने मोबाइल नंबर से लॉगिन करें। ग्राहक पैनल में “पार्सल देने / लेने का OTP” खोलें और केवल पार्सल लेते या देते समय ड्राइवर को OTP बताएँ।':'Sign in to Devbhoomi Safar using the sender or receiver number recorded for the parcel. Open Customer Panel → Parcel handover OTP. Share the OTP with the assigned driver only at handover.'})}/>
                <Button title={lang==='hi'?'पार्सल OTP खोलें':'Open parcel handover OTP'} onPress={()=>runBusy(async()=>{setParcelHandoverCodes({});setParcelHandoverRows(await listMyParcelHandoverCodes()||[]);go('parcelHandover');})}/>
              </>:null}
              <Text style={styles.cardSub}>{r.created_at || ''}</Text>
            </View>)}
        </>
      );
    }
    if (page === 'hotelBookingChat') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Hotel Booking Chat · होटल मालिक से सुरक्षित बातचीत</Text>
        <Text style={styles.cardSub}>मोबाइल नंबर साझा नहीं होगा। केवल इस बुकिंग के Customer और Hotel Owner संदेश देख सकते हैं। बुकिंग रद्द/समाप्त होने पर नया संदेश भेजना बंद रहेगा।</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <ScrollView style={{maxHeight:360}}>
            {chatMessages.map(message => <View key={message.id} style={{alignSelf:message.sender_id===hotelBookingChatSenderId?'flex-end':'flex-start',maxWidth:'88%',backgroundColor:message.sender_id===hotelBookingChatSenderId?'#E5F1FF':'#F1F3F5',padding:10,borderRadius:12,marginVertical:4}}>
              <Text style={styles.cardSub}>{message.sender_id===hotelBookingChatSenderId?'आप':'दूसरा प्रतिभागी'}</Text>
              <Text style={styles.cardTitle}>{message.body}</Text>
              <Text style={styles.cardSub}>{message.created_at?new Date(message.created_at).toLocaleString():''}</Text>
            </View>)}
            {!chatMessages.length ? <Text style={styles.empty}>अभी कोई संदेश नहीं है। बातचीत शुरू करें।</Text> : null}
          </ScrollView>
        </View>
        <TextInput style={styles.input} value={chatText} onChangeText={setChatText} placeholder={lang==='hi'?"जैसे: चेक-इन का समय क्या है?":"E.g. What is the check-in time?"} multiline maxLength={4000}/>
        <Button title="संदेश भेजें" disabled={!chatText.trim() || !hotelBookingChatThreadId} onPress={() => runBusy(async()=>{
          const sent = await sendHotelBookingChatMessage(hotelBookingChatThreadId,chatText);
          setChatMessages(old=>old.some(x=>x.id===sent.id)?old:[...old,sent]); setChatText('');
        })}/>
        <Button title="Chat बंद करें" color="#777" onPress={()=>{hotelBookingChatUnsub.current?.();hotelBookingChatUnsub.current=null;setHotelBookingChatThreadId(null);go('history');}}/>
      </>;
    }
    if (page === 'hotelService') {
      const locationText = String(form.address || '').trim().toLowerCase();
      const searchLat = Number(form.address_latitude);
      const searchLng = Number(form.address_longitude);
      const hasSearchPoint = Number.isFinite(searchLat) && Number.isFinite(searchLng) && form.address_latitude !== '' && form.address_longitude !== '';
      const distanceKm = (lat1, lon1, lat2, lon2) => {
        const rad = value => value * Math.PI / 180;
        const dLat = rad(lat2-lat1), dLon = rad(lon2-lon1);
        const a = Math.sin(dLat/2)**2 + Math.cos(rad(lat1))*Math.cos(rad(lat2))*Math.sin(dLon/2)**2;
        return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
      };
      const visibleHotels = (remoteItems || []).map(h => {
        const distance = hasSearchPoint && Number.isFinite(Number(h.latitude)) && Number.isFinite(Number(h.longitude))
          ? distanceKm(searchLat, searchLng, Number(h.latitude), Number(h.longitude)) : null;
        const textMatch = !locationText || `${h.address || ''} ${h.name || ''}`.toLowerCase().includes(locationText);
        return { ...h, _distanceKm: distance, _textMatch: textMatch };
      }).filter(h => hasSearchPoint ? (h._distanceKm !== null || h._textMatch) : h._textMatch)
        .sort((a,b) => hasSearchPoint ? (a._distanceKm ?? Number.POSITIVE_INFINITY)-(b._distanceKm ?? Number.POSITIVE_INFINITY) : 0);
      return <>{renderField('address')}
      <Button title={lang === 'hi' ? 'इस जगह के आसपास होटल खोजें' : 'Find hotels near this place'} onPress={() => runBusy(async () => {
        const rows = await getAvailableHotels(); setRemoteItems(rows || []);
      })} />
      {locationText ? <Text style={styles.cardSub}>चुनी जगह: {form.address} · {hasSearchPoint ? 'नजदीकी होटल दूरी के अनुसार दिखेंगे।' : 'स्थान के नाम/पते से मिलान किया जाएगा; सटीक दूरी के लिए map location चुनें।'}</Text> : null}
      {visibleHotels.map(h => <View key={h.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
        <Card title={h.name} subtitle={`${h.category || 'Hotel'} · ${h.address}${h._distanceKm !== null ? ` · ${h._distanceKm.toFixed(1)} km दूर` : ''}`} icon="🏨" imageUri={h.cover_image_url} />
        {h.facilities?.length ? <Text style={styles.cardSub}>सुविधाएँ: {h.facilities.join(' · ')}</Text> : null}
        {(h.hotel_images || []).filter(img => !img.is_cover && !img.room_id).map(img => img.image_url ? <Image key={img.id} source={{uri:img.image_url}} style={{width:'100%',height:150,borderRadius:10,marginVertical:4}} resizeMode="cover"/> : null)}
        <Text style={styles.cardSub}>उपलब्ध कमरे चुनें / Select a room type</Text>
        {(h.hotel_rooms || []).filter(r => r.active).map(room => <Card key={room.id}
          title={`${roomTypeLabel(room.room_type)} · ₹${room.price_per_night}/रात`}
          subtitle={`${room.total_inventory} कुल कमरे${room.max_adults==null?'':` · ${roomDetailLabel(room,lang)} · ${room.air_conditioned?'AC':'Non-AC'} · ${room.attached_bathroom?'Attached bathroom':'Shared bathroom'} · ${room.hot_water?'Hot water':''}`}`}
          icon="🛏️" imageUri={(h.hotel_images||[]).find(img=>img.room_id===room.id)?.image_url} onPress={() => {
            setHotelRoomCart([{ room_id: room.id, room_type: room.room_type, quantity: 1, guests: 1 }]);
            setForm({ hotel_id: h.id, room_id: room.id, room_type: room.room_type, guests: '1', quantity: '1', payment_method: 'pay_at_hotel' });
            setPage('hotelBooking');
          }} />)}
        {!(h.hotel_rooms || []).some(r => r.active) ? <Text style={styles.empty}>अभी कोई सक्रिय कमरा उपलब्ध नहीं है।</Text> : null}
      </View>)}
      {remoteItems.length > 0 && visibleHotels.length === 0 ? <Text style={styles.empty}>इस जगह के आसपास दर्ज coordinates वाला होटल नहीं मिला। दूसरा इलाका चुनें या होटल का नाम/पता लिखकर खोजें।</Text> : null}</>;
    }
    if (page === 'hotelBooking') {
      const bookingHotel = (remoteItems || []).find(h => h.id === form.hotel_id);
      const availableRoomChoices = (bookingHotel?.hotel_rooms || []).filter(r => r.active);
      const addRoomToCart = (room) => setHotelRoomCart(old => {
        const found = old.find(x => x.room_id === room.id);
        if (found) return old.map(x => x.room_id === room.id ? { ...x, quantity: Math.min(10, Number(x.quantity || 1) + 1) } : x);
        return [...old, { room_id: room.id, room_type: room.room_type, quantity: 1, guests: Number(form.guests || 1) }];
      });
      const changeCartQty = (roomId, delta) => setHotelRoomCart(old => old.map(x => x.room_id === roomId ? { ...x, quantity: Math.max(1, Math.min(10, Number(x.quantity || 1) + delta)) } : x));
      const removeCartRoom = (roomId) => setHotelRoomCart(old => old.filter(x => x.room_id !== roomId));
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>होटल बुकिंग · एक से अधिक कमरे चुनें</Text>
        {['check_in','check_out','guests'].map(f => renderField(f, f === 'guests' ? 'numeric' : 'default'))}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>कमरे जोड़ें</Text>
        {availableRoomChoices.map(room => <Card key={room.id} title={`${roomTypeLabel(room.room_type)} · ₹${room.price_per_night || '—'}/रात`} subtitle={[`कुल ${room.total_inventory} कमरे`,roomDetailLabel(room,lang)].filter(Boolean).join(' · ')} icon="🛏️" onPress={() => addRoomToCart(room)} />)}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>आपकी चुनी हुई Room List</Text>
        {hotelRoomCart.map(item => <View key={item.room_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{roomTypeLabel(item.room_type)}</Text>
          {!!roomDetailLabel(availableRoomChoices.find(room=>room.id===item.room_id)||{},lang) && <Text style={styles.cardSub}>{roomDetailLabel(availableRoomChoices.find(room=>room.id===item.room_id)||{},lang)}</Text>}
          <Text style={styles.cardSub}>कमरों की संख्या: {item.quantity}</Text>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            <Button title="−" color="#4267A5" onPress={() => changeCartQty(item.room_id, -1)} />
            <Button title="+" color="#173B8F" onPress={() => changeCartQty(item.room_id, 1)} />
            <Button title="हटाएँ" color="#B3261E" onPress={() => removeCartRoom(item.room_id)} />
          </View>
        </View>)}
        {!hotelRoomCart.length ? <Text style={styles.empty}>बुकिंग के लिए कम से कम एक कमरा जोड़ें।</Text> : null}
        <Button title={t.submit} onPress={submit} disabled={!hotelRoomCart.length} />
      </>;
    }
    if (page === 'sharing') {
      return <>
        <TripTypePreview />
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Sharing Taxi · उपलब्ध सीटों वाली Outstation गाड़ियाँ</Text>
        <Text style={styles.cardSub}>गाड़ी का पूरा रूट किराया तय रहेगा। निर्धारित प्रस्थान समय तक जितनी सीटें Confirm होंगी, उसी संख्या से किराया बाँटा जाएगा।</Text>
        <Button title={lang === 'hi' ? 'उपलब्ध Sharing Taxi खोजें' : 'Find available Sharing Taxis'} onPress={openSharingSearch} />
      </>;
    }
    if (page === 'sharingSearch') {
      const searchPickup = String(form.pickup || '').trim().toLocaleLowerCase();
      const searchDrop = String(form.drop || '').trim().toLocaleLowerCase();
      const roundSearch = form.trip_type === 'round';
      const matchingOutbound = trip => {
        const pickupSearchText = [trip.pickup, trip.pickup_district, trip.pickup_locality].filter(Boolean).join(' ').toLocaleLowerCase();
        const pickupMatch = !searchPickup || pickupSearchText.includes(searchPickup);
        const dropMatch = !searchDrop || String(trip.drop_location || '').toLocaleLowerCase().includes(searchDrop);
        const tripDate = trip.departure_at ? new Date(trip.departure_at) : null;
        const requestedDate = form.date ? new Date(`${form.date}T00:00:00`) : null;
        const dateMatch = !form.date || (tripDate && requestedDate && tripDate.toDateString() === requestedDate.toDateString());
        // Passenger chooses only travel date and pickup area. Departure time is set by driver.
        return pickupMatch && dropMatch && dateMatch;
      };
      const localDateKey = x => {const d=new Date(x);return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`;};
      const pairs = roundSearch ? (remoteItems||[]).filter(pair=>pair?.outbound && pair?.return && matchingOutbound(pair.outbound) && (!form.return_date || localDateKey(pair.return.departure_at)===form.return_date)) : [];
      const visibleSharingTrips = roundSearch ? pairs.map(pair=>({...pair.outbound, round_trip_leg:'outbound',round_trip_other:pair.return})) : (remoteItems||[]).filter(matchingOutbound);
      return <>
        <TripTypePreview />
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Sharing Outstation · अपनी यात्रा खोजें</Text>
        <Text style={styles.cardSub}>From और To चुनें, यात्रा की तारीख डालें और Search करें। ड्राइवर का Departure Time और उपलब्ध सीटें Search Results में दिखेंगी।</Text>
        <View style={premiumActive ? premiumLayout.formGroup : undefined}>
        <Text style={styles.cardSub}>FROM · कहाँ से जाना है?</Text>
        {renderField('pickup')}
        <Text style={styles.cardSub}>TO · कहाँ जाना है?</Text>
        {renderField('drop')}
        <Text style={styles.cardSub}>DEPARTURE DATE · यात्रा की तारीख</Text>
        {renderField('date')}
        {roundSearch?renderField('return_date'):null}
        </View>
        {insuranceTargetNotice()}
        {roundSearch?<Text style={styles.cardSub}>{lang==='hi'?'एक ही गाड़ी की आने-जाने की उपलब्ध यात्रा दिखेगी। दोनों तरफ की सीट चुनकर एक साथ अनुरोध भेजें। ड्राइवर की मंजूरी हर दिशा के लिए अलग होगी।':'Both departures use the same vehicle. Select seats in each direction and submit both requests together; driver confirmations are independent.'}</Text>:null}
        <Button title={lang === 'hi' ? 'गाड़ियाँ खोजें' : 'Search available taxis'} onPress={searchSharingRoute} />
        {autoRouteStatus ? <Text style={styles.cardSub}>{autoRouteStatus}</Text> : null}
        {mapRoutePoints.length > 1 && mapRouteCenter ? <View style={{marginTop:10,marginBottom:10,borderRadius:14,overflow:'hidden',borderWidth:1,borderColor:'#DCE7EF'}}>
          <Text style={[styles.sectionTitle,{paddingHorizontal:10,paddingTop:8}]}>{lang==='hi'?'Sharing का सड़क Route':'Sharing road route'}</Text>
          {Platform.OS === 'android' ? <MapView key={`sharing-search-${form.route_updated_at || ''}`} provider={PROVIDER_GOOGLE} style={{width:'100%',height:230}}
            initialRegion={{latitude:mapRouteCenter.latitude,longitude:mapRouteCenter.longitude,latitudeDelta:Math.max(0.02,mapRouteSpan*1.6),longitudeDelta:Math.max(0.02,mapRouteSpan*1.6)}}
            mapType="standard" loadingEnabled toolbarEnabled={false} showsCompass zoomEnabled scrollEnabled>
            {mapRouteMarkers.map(marker => <Marker key={marker.id} coordinate={marker.coordinates} title={marker.title} description={marker.snippet}/>)}
            <Polyline coordinates={mapRoutePoints} strokeColor="#2458C6" strokeWidth={6} lineCap="round" lineJoin="round"/>
          </MapView> : <Text style={styles.cardSub}>Map Android ऐप में उपलब्ध होगा।</Text>}
          <Text style={[styles.cardSub,{padding:10}]}>{Number(form.distance_km || 0).toFixed(1)} km · {form.route_duration || ''}</Text>
        </View> : null}
        {form.sharing_searched ? <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>आपके रूट की उपलब्ध गाड़ियाँ / Available trips</Text> : null}
        <Text style={styles.cardSub}>हर trip का seat map केवल Devbhoomi Safar से स्वीकृत सीट व्यवस्था और server snapshot से खुलेगा। Layout न होने पर सीट नंबर बुक नहीं होंगे।</Text>
        {form.sharing_searched ? <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Pickup कैसे करेंगे?</Text> : null}
        {form.sharing_searched ? <>
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Pickup कैसे करेंगे?</Text>
          <View style={{flexDirection:'row',gap:8}}>
            <View style={{flex:1}}><Button title={(form.pickup_option||'self')==='self'?'✓ खुद Pickup Point पर आएँ':'खुद Pickup Point पर आएँ'} color={(form.pickup_option||'self')==='self'?ORANGE:GREEN} onPress={()=>setForm(old=>({...old,pickup_option:'self',home_pickup_address:''}))}/></View>
            <View style={{flex:1}}><Button title={form.pickup_option==='home'?'✓ Home Pickup':'Home Pickup'} color={form.pickup_option==='home'?ORANGE:GREEN} onPress={()=>update('pickup_option','home')}/></View>
          </View>
          {form.pickup_option==='home' ? <><Text style={styles.cardSub}>Home Pickup कम-से-कम 2 घंटे पहले चुनें। ड्राइवर की मंजूरी जरूरी है। ₹100 एडवांस कुल किराये में एडजस्ट होगा। Pickup Point से घर तक की Google Maps सड़क दूरी का आने-जाने का चार्ज ₹12/km प्रति यात्री लगेगा; ड्राइवर Reject करे तो यह चार्ज और एडवांस लागू नहीं होगा।</Text>{renderField('home_pickup_address')}</> : <Text style={styles.cardSub}>खुद Pickup Point पर पहुँचने पर कोई Advance नहीं लगेगा।</Text>}
        </> : null}
        {form.sharing_searched ? visibleSharingTrips.map(trip => <View key={trip.id} style={{marginBottom:10}}>
          {trip.round_trip_other?<View style={premiumLayout.formGroup}>
            <Text style={styles.cardTitle}>{lang==='hi'?'आना-जाना · एक ही वाहन':'Round trip · same vehicle'}</Text>
            <Text style={styles.cardSub}>{trip.pickup} → {trip.drop_location} · {new Date(trip.departure_at).toLocaleString()} · {trip.available_seats} {lang==='hi'?'खाली सीटें':'available seats'}</Text>
            <Text style={styles.cardSub}>{trip.round_trip_other.pickup} → {trip.round_trip_other.drop_location} · {new Date(trip.round_trip_other.departure_at).toLocaleString()} · {trip.round_trip_other.available_seats} {lang==='hi'?'खाली सीटें':'available seats'}</Text>
            <Text style={styles.cardSub}>{lang==='hi'?'पूरी गाड़ी का किराया (जाना + लौटना)':'Whole-vehicle route fare (out + return)'}: ₹{Number(trip.total_route_fare||0).toFixed(2)} + ₹{Number(trip.round_trip_other.total_route_fare||0).toFixed(2)} · {lang==='hi'?'प्रति सीट दोनों दिशाओं का अंतिम किराया अलग-अलग confirmed सीटों पर तय होगा।':'Each direction’s final per-seat fare is calculated from confirmed seats.'}</Text>
            <Text style={styles.cardSub}>{lang==='hi'?'प्रति सीट अनुमान (जाना + वापसी)':'Estimated per seat (out + return)'}: ₹{Number(trip.fare_per_seat||0).toFixed(2)} + ₹{Number(trip.round_trip_other.fare_per_seat||0).toFixed(2)} · {lang==='hi'?'अंतिम किराया हर दिशा में अलग तय होगा।':'Final fare is locked independently for each leg.'}</Text>
          </View>:null}
          <View style={{flexDirection:'row',alignItems:'center',gap:10,backgroundColor:'#EAF5FF',borderWidth:1.5,borderColor:'#B7DDF7',borderRadius:16,padding:8,marginBottom:6}}>
            <Image source={/tempo|traveller|bus|van/i.test(String(trip.vehicle_type || trip.vehicle_category || trip.vehicle_name || '')) ? require('./assets/vehicle3d/tempo_traveller.png') : /bolero|max/i.test(String(trip.vehicle_type || trip.vehicle_category || trip.vehicle_name || '')) ? require('./assets/vehicle3d/bolero.png') : /sedan|car/i.test(String(trip.vehicle_type || trip.vehicle_category || trip.vehicle_name || '')) ? require('./assets/vehicle3d/sharing_car.png') : require('./assets/vehicle3d/suv.png')} resizeMode="contain" style={{width:112,height:70}} />
            <View style={{flex:1}}><Text style={{color:DARK,fontSize:15,fontWeight:'900'}}>🚘 {trip.vehicle_name || trip.vehicle_type || trip.vehicle_category || 'उपलब्ध Sharing Taxi'}</Text><Text style={{color:'#526B83',fontSize:12,fontWeight:'700'}}>खाली सीटें: {trip.available_seats} · कुल: {trip.total_seats}</Text></View>
          </View>
          <Text style={styles.cardSub}>रूट: {trip.pickup} → {trip.drop_location}</Text>
          <Text style={styles.cardSub}>{trip.pickup_district || ''}{trip.pickup_locality ? ` · ${trip.pickup_locality}` : ''} · {new Date(trip.departure_at).toLocaleString()} · कुल सीट {trip.total_seats} · भरी {Number(trip.booked_seats || 0)} · खाली {trip.available_seats} · पूरी गाड़ी ₹{Number(trip.total_route_fare || 0).toFixed(2)} · प्रति सीट {trip.fare_locked_at ? `₹${trip.fare_per_seat}` : 'कटऑफ पर तय होगा'}</Text>
          {trip.original_route_fare != null ? <Text style={styles.cardSub}>Original Route Fare: ₹{Number(trip.original_route_fare).toFixed(2)} · Discount: {Number(trip.discount_percent || 0)}% (₹{Number(trip.discount_amount || 0).toFixed(2)}) · Final Route Fare: ₹{Number(trip.total_route_fare || 0).toFixed(2)}</Text> : null}
          <Button title={sharingSeatTrip?.id === trip.id ? 'सीट मैप खुला है' : 'गाड़ी चुनें · सीटें देखें'} color={sharingSeatTrip?.id === trip.id ? GREEN : ORANGE} onPress={() => runBusy(async () => {
            const [rows, returnRows] = await Promise.all([getSharingTripSeatMap(trip.id),trip.round_trip_other?getSharingTripSeatMap(trip.round_trip_other.id):Promise.resolve([])]);
            if (trip.round_trip_other && (!Array.isArray(returnRows)||!returnRows.length)) throw new Error('Return seat map unavailable.');
            setSharingReturnSeatMap(returnRows); setSharingReturnSeatCodes([]);
            if (!Array.isArray(rows) || !rows.length) throw new Error('इस वाहन का Devbhoomi Safar से स्वीकृत सीट व्यवस्था अभी उपलब्ध नहीं है। मंजूरी और सीटों की पुष्टि के बाद ही सीट नंबर बुक होंगे।');
            setSharingSeatTrip(trip);
            setSharingSeatMap(rows);
            setSharingSelectedSeatCodes([]);
          })} />
          {sharingSeatTrip?.id === trip.id ? <View style={{marginTop:8,padding:10,borderRadius:12,borderWidth:1,borderColor:'#B7DDF7',backgroundColor:'#F4FAFF'}}>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Physical Seat Map · {trip.vehicle_name || trip.vehicle_type || trip.vehicle_category || 'Vehicle'}</Text>
            <Text style={styles.cardSub}>केवल server से मिले वास्तविक seat codes दिखाए जा रहे हैं। Driver seat शामिल नहीं है।</Text>
            <View style={{flexDirection:'row',flexWrap:'wrap',gap:8,marginVertical:8}}>
              {sharingSeatMap.map(seat => {
                const code = String(seat.seat_code || seat.seatCode || '');
                const status = String(seat.seat_status || seat.status || 'unavailable');
                const available = status === 'available';
                const selected = sharingSelectedSeatCodes.includes(code);
                const zone = String(seat.seat_zone || seat.zone || '');
                return <TouchableOpacity key={`${trip.id}-${code}`} disabled={!available} onPress={() => { setSharingSelectedSeatCodes(old => selected ? old.filter(x=>x!==code) : [...old,code]); if (!selected) setSharingPassengerDetails(current => ({...current,[code]:current[code] || {full_name:'',age:'',gender:'',phone:'',insurance_consent:false}})); }} style={{minWidth:64,padding:10,borderRadius:10,alignItems:'center',backgroundColor:selected?ORANGE:available?'#DDF4E7':'#E3E8ED',borderWidth:1,borderColor:selected?'#C76A00':available?'#63A77B':'#B8C1C9'}}>
                  <Text style={{fontWeight:'900',color:available?'#17324D':'#6B7782'}}>{code}</Text>
                  <Text style={{fontSize:10,color:'#526B83'}}>{zone==='front'?'Front':zone==='middle'?'Middle':zone==='rear'?'Rear':zone}</Text>
                  <Text style={{fontSize:10,color:'#526B83'}}>{available?(selected?'Selected':'Available'):status}</Text>
                  {Number(seat.surcharge_inr || 0)>0 ? <Text style={{fontSize:10,color:'#9A4F00'}}>+₹{Number(seat.surcharge_inr).toFixed(0)}</Text> : null}
                </TouchableOpacity>;
              })}
            </View>
            <Text style={styles.cardSub}>चुनी सीटें: {sharingSelectedSeatCodes.join(', ') || 'कोई नहीं'} · Seat Extra: ₹{sharingSeatMap.filter(seat => sharingSelectedSeatCodes.includes(String(seat.seat_code || seat.seatCode || ''))).reduce((sum,seat) => sum + Number(seat.surcharge_inr || 0),0).toFixed(0)}</Text>
            {trip.round_trip_other?<View style={premiumLayout.formGroup}>
              <Text style={styles.cardTitle}>{lang==='hi'?'वापसी की सीटें':'Return seats'}</Text>
              <Text style={styles.cardSub}>{lang==='hi'?'जाने और वापसी की सीटों की संख्या समान रखें। सीट चुनने के क्रम से यात्रियों का मिलान होगा। वापसी पर स्वयं Pickup Point पहुँचें।':'Select the same number of return seats. Passengers are mapped in selection order. Return pickup is self pickup.'}</Text>
              <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>
                {sharingReturnSeatMap.map(seat=>{const code=String(seat.seat_code||seat.seatCode||'');const available=String(seat.seat_status||seat.status)==='available';const selected=sharingReturnSeatCodes.includes(code);return <TouchableOpacity key={'return-'+code} disabled={!available} onPress={()=>setSharingReturnSeatCodes(old=>selected?old.filter(x=>x!==code):[...old,code])} style={{minWidth:64,padding:10,borderRadius:10,backgroundColor:selected?ORANGE:available?'#DDF4E7':'#E3E8ED'}}><Text style={{color:DARK,fontWeight:'800'}}>{code}</Text><Text style={styles.cardSub}>{available?(selected?'Selected':'Available'):'Unavailable'}</Text>{Number(seat.surcharge_inr||0)>0?<Text style={styles.cardSub}>+₹{Number(seat.surcharge_inr).toFixed(0)}</Text>:null}</TouchableOpacity>})}
              </View>
              <Text style={styles.cardSub}>{sharingSelectedSeatCodes.map((code,index)=>code+' → '+(sharingReturnSeatCodes[index]||'—')).join(' · ')}</Text>
            </View>:null}
            {sharingSelectedSeatCodes.map(code => {
              const passenger = sharingPassengerDetails[code] || {full_name:'',age:'',gender:'',phone:'',insurance_consent:false};
              const patchPassenger = patch => setSharingPassengerDetails(current => ({...current,[code]:{...(current[code] || passenger),...patch}}));
              return <View key={'passenger-'+code} style={{marginTop:10,padding:10,borderWidth:1,borderColor:'#DCE7EF',borderRadius:10,backgroundColor:'#FFFFFF'}}>
                <Text style={styles.cardTitle}>यात्री विवरण · सीट {code}</Text>
                <TextInput fieldTitle={lang==='hi'?"यात्री का पूरा नाम":"Passenger full name"} style={styles.input} value={passenger.full_name} onChangeText={full_name=>patchPassenger({full_name})} placeholder={lang==='hi'?"जैसे: रवि शर्मा":"E.g. Ravi Sharma"} placeholderTextColor={FORM_HINT_COLOR} />
                <TextInput fieldTitle={lang==='hi'?"यात्री की उम्र (वर्ष)":"Passenger age (years)"} style={[styles.input,{marginTop:8}]} value={String(passenger.age || '')} onChangeText={age=>patchPassenger({age:age.replace(/[^0-9]/g,'').slice(0,3)})} keyboardType="number-pad" placeholder={lang==='hi'?"जैसे: 35":"E.g. 35"} placeholderTextColor={FORM_HINT_COLOR} />
                <Text style={styles.cardSub}>लिंग चुनें</Text>
                <View style={{flexDirection:'row',flexWrap:'wrap',gap:6,marginTop:5}}>
                  {[['female','महिला'],['male','पुरुष'],['other','अन्य'],['prefer_not_to_say','नहीं बताना']].map(([value,label]) => <TouchableOpacity key={value} onPress={()=>patchPassenger({gender:value})} style={{padding:8,borderRadius:8,backgroundColor:passenger.gender===value?ORANGE:'#EEF3F7',borderWidth:1,borderColor:passenger.gender===value?'#C76A00':'#DCE7EF'}}><Text style={{color:DARK,fontWeight:'700'}}>{label}</Text></TouchableOpacity>)}
                </View>
                <TextInput fieldTitle={lang==='hi'?"यात्री का मोबाइल":"Passenger mobile"} style={[styles.input,{marginTop:8}]} value={passenger.phone} onChangeText={phone=>patchPassenger({phone:phone.replace(/[^0-9]/g,'').slice(0,15)})} keyboardType="phone-pad" placeholder={lang==='hi'?"जैसे: 98••••••••":"E.g. 98••••••••"} placeholderTextColor={FORM_HINT_COLOR} />
                <TouchableOpacity onPress={()=>patchPassenger({insurance_consent:!passenger.insurance_consent})} style={{flexDirection:'row',alignItems:'center',marginTop:10,paddingVertical:5}}>
                  <Text style={{fontSize:18,marginRight:8}}>{passenger.insurance_consent?'☑':'☐'}</Text>
                  <Text style={[styles.cardSub,{flex:1,color:DARK}]}>मैं इस यात्री की जानकारी Insurance हेतु साझा करने की सहमति की पुष्टि करता/करती हूँ।</Text>
                </TouchableOpacity>
              </View>;
            })}
            <Text style={styles.cardSub}>Insurer की वास्तविक API पुष्टि और Policy Reference मिलने तक किसी यात्री को insured या Policy Issued नहीं दिखाया जाएगा।</Text>
            <Button title={`यात्री विवरण सहित ${sharingSelectedSeatCodes.length} सीट बुकिंग अनुरोध भेजें`} disabled={!sharingSelectedSeatCodes.length || (!!trip.round_trip_other && sharingReturnSeatCodes.length!==sharingSelectedSeatCodes.length)} onPress={() => runBusy(async () => {
              if (new Date(trip.departure_at).getTime() <= Date.now()) throw new Error('इस ट्रिप का बुकिंग समय निकल गया है।');
              if (sharingSelectedSeatCodes.length > Number(trip.available_seats)) throw new Error('चुनी हुई सीटें उपलब्ध संख्या से अधिक हैं। Refresh करें।');
              const passengers = sharingSelectedSeatCodes.map(code => ({seat_code:code,...(sharingPassengerDetails[code] || {})}));
              for (const passenger of passengers) {
                if (!passenger.full_name || passenger.full_name.trim().length < 2) throw new Error('हर यात्री का पूरा नाम भरें।');
                if (!Number.isInteger(Number(passenger.age)) || Number(passenger.age) < 1 || Number(passenger.age) > 110) throw new Error('हर यात्री की सही उम्र भरें।');
                if (!['female','male','other','prefer_not_to_say'].includes(passenger.gender)) throw new Error('हर यात्री का लिंग चुनें।');
                if (!/^[0-9]{10,15}$/.test(String(passenger.phone || '').replace(/[^0-9]/g,''))) throw new Error('हर यात्री का सही मोबाइल नंबर भरें।');
                if (passenger.insurance_consent !== true) throw new Error('हर यात्री के Insurance data sharing consent की पुष्टि करें।');
              }
              let bookingId;
              const requestSeats = (pickupOption, address, distance) => trip.round_trip_other ?
                bookSharingRoundTrip(trip.id,trip.round_trip_other.id,sharingSelectedSeatCodes,sharingReturnSeatCodes,passengers,pickupOption,address,distance) :
                bookSharingSeatNumbersWithPassengers(trip.id,sharingSelectedSeatCodes,passengers,pickupOption,address,distance);
              if (form.pickup_option==='home') {
                if (!String(form.home_pickup_address||'').trim()) throw new Error('Home Pickup का पूरा पता भरें।');
                const homeRoute = await getDrivingRoute(trip.pickup, String(form.home_pickup_address).trim(), {}, lang);
                if (!Number(homeRoute.distanceKm) || Number(homeRoute.distanceKm)>100) throw new Error('Home Pickup की Google Maps दूरी सही नहीं मिली।');
                bookingId = await requestSeats('home',form.home_pickup_address,Number(homeRoute.distanceKm));
              } else {
                bookingId = await requestSeats('self',null,null);
              }
              Alert.alert('रिक्वेस्ट भेज दी गई', trip.round_trip_other?'जाने और लौटने की दोनों सीट रिक्वेस्ट एक साथ भेजी गई हैं। ड्राइवर की अलग-अलग मंजूरी के बाद ही सीटें Confirm होंगी।':`${sharingSelectedSeatCodes.length} चुनी हुई सीटों की रिक्वेस्ट ड्राइवर को भेजी गई है। सीट तभी Confirm होगी जब ड्राइवर स्वीकार करेगा।`);
              setSharingReturnSeatCodes([]);setSharingReturnSeatMap([]);setSharingSeatTrip(null);
              setSharingSelectedSeatCodes([]);
              setSharingPassengerDetails({});
              const [freshTrips, freshSeats] = await Promise.all([roundSearch?getAvailableSharingRoundTrips():getAvailableSharedTrips(), getSharingTripSeatMap(trip.id)]);
              setRemoteItems(freshTrips || []); setSharingSeatMap(freshSeats || []);
            })} />
            <Text style={styles.cardSub}>Seat status: हरा = उपलब्ध, नारंगी = आपकी चुनी सीट, धूसर = बुक/बंद। वास्तविक reservation server की atomic RPC से ही होगी।</Text>
          </View> : null}
        </View>) : null}
        {form.sharing_searched && !visibleSharingTrips.length ? <Text style={styles.empty}>इस From–To और तारीख के लिए अभी कोई Sharing Taxi उपलब्ध नहीं है।</Text> : null}
      </>;
    }
    if (page === 'subscription' && role === 'driver') {
      const sub = driverSubscriptionData.subscription;
      const active = sub?.status === 'trialing' && sub.trial_ends_at && new Date(sub.trial_ends_at) > new Date()
        ? `Trial सक्रिय · ${new Date(sub.trial_ends_at).toLocaleDateString()}`
        : sub?.status === 'active' && sub.current_period_end && new Date(sub.current_period_end) > new Date()
          ? `Active · ${new Date(sub.current_period_end).toLocaleDateString()} तक` : 'Inactive / Expired';
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Driver Subscription / ड्राइवर सब्सक्रिप्शन</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>वर्तमान स्थिति: {active}</Text><Text style={styles.cardSub}>Subscription केवल Approved Driver के लिए है। Pending payment पर ride accept करने की अनुमति नहीं मिलेगी। पहले से accepted/ongoing ride जारी रहेगी।</Text></View>
        {driverSubscriptionData.enabled!==true?<Text style={styles.cardSub}>{lang==='hi'?'सेवा शीघ्र शुरू होगी।':'Coming soon'}</Text>:<Text style={styles.sectionTitle}>प्लान चुनें</Text>}
        {(driverSubscriptionData.enabled===true?driverSubscriptionData.plans||[]:[]).map(plan => <View key={plan.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{plan.name} · ₹{Number(plan.price_inr).toFixed(0)}</Text><Text style={styles.cardSub}>{plan.duration_days} दिन · Auto-renew नहीं</Text>
          <Button title="इस प्लान का Payment Request भेजें" onPress={() => runBusy(async () => { const paymentId = await requestDriverSubscription(plan.id); const latest = await getDriverSubscriptionOverview(); setDriverSubscriptionData(latest); Alert.alert('Request भेज दी गई', `Payment Request ID: ${paymentId}
यह Manual Verification है। Devbhoomi Safar भुगतान की पुष्टि करके सदस्यता चालू करेगा। Online payment gateway अभी connect नहीं है।`); })} />
        </View>)}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Payment History</Text>
        {(driverSubscriptionData.payments || []).map(payment => <View key={payment.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>{payment.plan_id} · ₹{payment.amount_inr}</Text><Text style={styles.cardSub}>Status: {payment.status} · {new Date(payment.created_at).toLocaleString()}</Text></View>)}
        <Button title="स्थिति Refresh करें" onPress={() => runBusy(async () => setDriverSubscriptionData(await getDriverSubscriptionOverview()))} />
      </>;
    }
    if (page === 'subscriptionPayments' && role === 'admin' && adminMenuAllowed('subscriptionPayments')) {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Driver Subscription Payment Review</Text>
        <Text style={styles.cardSub}>Driver से प्राप्त payment को अपने payment records/UPI statement से जाँचने के बाद ही Paid करें। यह स्क्रीन अपने-आप payment collect नहीं करती।</Text>
        <Button title="Payment Requests Refresh करें" onPress={() => runBusy(async () => setAdminSubscriptionPayments(await getAdminDriverSubscriptionPayments() || []))} />
        {(adminSubscriptionPayments || []).map(payment => <View key={payment.payment_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{payment.driver_name || 'Driver'} · ₹{payment.amount_inr}</Text>
          <Text style={styles.cardSub}>Mobile: {payment.driver_phone || '—'} · Plan: {payment.plan_name} · Status: {payment.payment_status}</Text>
          <Text style={styles.cardSub}>Driver ID: {payment.driver_id}</Text>
          <Text style={styles.cardSub}>{new Date(payment.created_at).toLocaleString()}</Text>
          {payment.payment_status === 'pending' || payment.payment_status === 'under_review' ? <View style={{flexDirection:'row',gap:8}}><View style={{flex:1}}><Button title="Payment Verified — Activate" color={SUCCESS} onPress={() => Alert.alert('Payment verify करें', 'क्या आपने bank/UPI में payment वास्तव में प्राप्त होने की पुष्टि कर ली है?', [{text:'रद्द करें',style:'cancel'},{text:'हाँ, Activate करें',onPress:() => runBusy(async () => { await reviewAdminDriverSubscriptionPayment(payment.payment_id,'paid','Admin verified manually'); setAdminSubscriptionPayments(await getAdminDriverSubscriptionPayments() || []); Alert.alert('Subscription Active','Driver का चुना हुआ plan activate हो गया।'); })}])} /></View><View style={{flex:1}}><Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { await reviewAdminDriverSubscriptionPayment(payment.payment_id,'failed','Payment not verified'); setAdminSubscriptionPayments(await getAdminDriverSubscriptionPayments() || []); })} /></View></View> : null}
        </View>)}
        {!adminSubscriptionPayments.length ? <Text style={styles.empty}>अभी कोई Subscription Payment Request नहीं है।</Text> : null}
      </>;
    }
    if(page==='parcelHandover'&&role==='customer'){
      const refresh=async()=>{setParcelHandoverCodes({});setParcelHandoverRows(await listMyParcelHandoverCodes()||[]);};
      return <>
        <Header title={lang==='hi'?'पार्सल देने / लेने का OTP':'Parcel handover OTP'} />
        <Text style={styles.cardSub}>{lang==='hi'?'जिस नंबर पर पार्सल भेजा या मँगाया गया है, उसी नंबर से लॉगिन करें। केवल पार्सल देते या लेते समय OTP ड्राइवर को दिखाएँ।':'Sign in with the sender or receiver number used for the parcel. Show the OTP only at handover.'}</Text>
        <Button title={lang==='hi'?'पार्सल सूची ताज़ा करें':'Refresh parcels'} onPress={()=>runBusy(refresh)} />
        {!parcelHandoverRows.length?<Text style={styles.empty}>{lang==='hi'?'अभी आपके नंबर के लिए देने या लेने का पार्सल उपलब्ध नहीं है।':'No parcel is currently ready for handover to or from your number.'}</Text>:null}
        {parcelHandoverRows.map(x=>{const k=x.booking_id+':'+x.challenge_type, code=parcelHandoverCodes[k];return <View key={k} style={styles.record}>
          <Text style={styles.cardTitle}>{x.pickup} → {x.drop_location}</Text>
          <Text style={styles.cardSub}>{x.challenge_type==='pickup'?(lang==='hi'?'पार्सल देना है':'Hand parcel to driver'):(lang==='hi'?'पार्सल लेना है':'Receive parcel from driver')}</Text>
          {code&&code.expiresAt>Date.now()?<><Text selectable style={{fontSize:25,color:DARK,fontWeight:'900',textAlign:'center',letterSpacing:4,marginVertical:12}}>{code.otp}</Text><Text style={styles.cardSub}>{lang==='hi'?'यह OTP 5 मिनट तक मान्य है।':'This OTP is valid for 5 minutes.'}</Text></>:<Button title={lang==='hi'?'OTP बनाएँ':'Generate OTP'} disabled={busy} onPress={()=>runBusy(async()=>{const result=await generateParcelHandoverOtp(x.booking_id,x.challenge_type);setParcelHandoverCodes(old=>({...old,[k]:{otp:result.otp,expiresAt:Date.now()+Math.min(result.expires_in_seconds||300,300)*1000}}));})}/>}
        </View>})}
      </>;
    }
    if (page === 'parcelDriver' && role === 'driver') {
      const refreshParcels = async () => setDriverParcelRows(await getMyTripParcels() || []);
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी Trip की Parcel Deliveries</Text>
        <Text style={styles.cardSub}>आपकी Devbhoomi Safar से स्वीकृत Personal Outstation Route या Sharing Trip से जुड़ी accepted Parcel bookings यहाँ दिखेंगी।</Text>
        <Button title="Refresh Parcel List" onPress={() => runBusy(refreshParcels)} />
        {driverParcelRows.map(item => <View key={item.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.pickup} → {item.drop_location}</Text>
          <Text style={styles.cardSub}>Status: {item.status} · {item.parcel_details?.description || 'Parcel'}</Text>
          <Text style={styles.cardSub}>Sender: {item.parcel_details?.sender_name || '—'} · Receiver: {item.parcel_details?.receiver_name || '—'}</Text>
          {item.status === 'accepted' ? <>
            <Text style={styles.cardSub}>{lang==='hi'?'भेजने वाले को अपने मोबाइल से Devbhoomi Safar में पार्सल OTP खोलने और कोड दिखाने को कहें।':'Ask the sender to open Parcel handover OTP in Devbhoomi Safar and show their code.'}</Text>
            <><TextInput fieldTitle={lang==='hi'?"पार्सल Pickup OTP":"Parcel pickup OTP"} style={styles.input} keyboardType="number-pad" maxLength={6} placeholder={lang==='hi'?"भेजने वाले का 6 अंकों का OTP":"Sender’s 6-digit OTP"} value={form[`parcel_pickup_otp_${item.id}`] || ''} onChangeText={v=>update(`parcel_pickup_otp_${item.id}`,v.replace(/\D/g,'').slice(0,6))}/><Button title="Pickup OTP सत्यापित करें" onPress={() => runBusy(async () => { await verifyMyParcelOtp(item.id,'pickup',form[`parcel_pickup_otp_${item.id}`]); await refreshParcels(); Alert.alert('Pickup सत्यापित','Parcel अब picked up है।'); })}/></>
          </> : null}
          {item.status === 'picked_up' ? <Button title="Parcel को Transit में डालें" onPress={() => runBusy(async () => { await setMyParcelInTransit(item.id); await refreshParcels(); })}/> : null}
          {item.status === 'in_transit' ? <>
            <Text style={styles.cardSub}>{lang==='hi'?'प्राप्तकर्ता अपने सत्यापित मोबाइल नंबर से ऐप में लॉगिन कर पार्सल OTP बनाएँगे। उनसे कोड लें।':'Ask the receiver to sign in with their verified number and generate their handover OTP.'}</Text>
            <>
              <TextInput fieldTitle={lang==='hi'?"पार्सल Delivery OTP":"Parcel delivery OTP"} style={styles.input} keyboardType="number-pad" maxLength={6} placeholder={lang==='hi'?"प्राप्तकर्ता का 6 अंकों का OTP":"Recipient’s 6-digit OTP"} value={form[`parcel_delivery_otp_${item.id}`] || ''} onChangeText={v=>update(`parcel_delivery_otp_${item.id}`,v.replace(/\D/g,'').slice(0,6))}/>
              <Button title={parcelProofPhotos[item.id] ? 'Delivery Photo चुनी गई ✓' : 'Delivery Photo लें / चुनें'} onPress={()=>chooseParcelProofImage(item.id,'delivery')}/>
              <Button title={parcelSignaturePhotos[item.id] ? 'Receiver Signature Photo चुनी गई ✓' : 'Receiver Signature फोटो लें / चुनें'} onPress={()=>chooseParcelProofImage(item.id,'signature')}/>
              <Button title="OTP + Photo + Signature से Delivery Confirm करें" color={SUCCESS} onPress={()=>runBusy(async()=>{await verifyMyParcelOtp(item.id,'delivery',form[`parcel_delivery_otp_${item.id}`],parcelProofPhotos[item.id],parcelSignaturePhotos[item.id]);await refreshParcels();Alert.alert('Delivery Confirmed','Receiver OTP और दोनों proof सुरक्षित दर्ज हो गए।');})}/>
            </>
          </> : null}
        </View>)}
        {!driverParcelRows.length ? <Text style={styles.empty}>अभी आपकी Trip पर कोई accepted Parcel booking नहीं है।</Text> : null}
      </>;
    }
    if (page === 'rides' && role === 'driver') {
      const refreshDriverRides = async () => {
        // Keep each feed independent: a Sharing Trips error must not hide regular taxi rides.
        const results = await Promise.allSettled([getOpenTaxiBookings(), getMyActiveTaxiRides(), getMySharingTrips(), getMyPendingSharingRequests(), getMySharingHomePickupAdvances(), getMyPendingHomePickupRequests()]);
        if (results[0].status === 'fulfilled') setRoleItems(results[0].value || []);
        else console.warn('Open taxi rides refresh failed:', results[0].reason?.message || results[0].reason);
        if (results[1].status === 'fulfilled') setActiveDriverRides(results[1].value || []);
        else console.warn('Active taxi rides refresh failed:', results[1].reason?.message || results[1].reason);
        if (results[2].status === 'fulfilled') setSharingDriverTrips(results[2].value || []);
        else console.warn('Sharing trips refresh failed:', results[2].reason?.message || results[2].reason);
        if (results[3].status === 'fulfilled') setPendingSharingRequests(results[3].value || []);
        else console.warn('Pending sharing requests refresh failed:', results[3].reason?.message || results[3].reason);
        if (results[4].status === 'fulfilled') setSharingHomePickupAdvances(results[4].value || []);
        else console.warn('Home Pickup advance list refresh failed:', results[4].reason?.message || results[4].reason);
        if (results[5].status === 'fulfilled') setPendingHomePickupRequests(results[5].value || []);
        else console.warn('Pending Home Pickup requests refresh failed:', results[5].reason?.message || results[5].reason);
        setDriverRideRefreshAt(new Date());
        const failedFeeds = results.map((item, index) => item.status === 'rejected' ? ['Open Rides', 'Active Rides', 'Sharing Trips', 'Pending Sharing Requests', 'Home Pickup Advances', 'Pending Home Pickup Requests'][index] : null).filter(Boolean);
        setDriverRideRefreshError(failedFeeds.length ? `${failedFeeds.join(', ')} Refresh नहीं हो सके।` : '');
        if (results.every(item => item.status === 'rejected')) {
          throw new Error('कोई भी Ride सूची Refresh नहीं हो सकी। Internet और Driver Approval जाँचें।');
        }
      };
      const nextStatus = { accepted: 'driver_arriving', ongoing: 'completed' };
      const statusLabel = { accepted: 'Driver Arriving', ongoing: 'Complete Ride' };
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Driver status: {driverOnline ? 'ONLINE' : 'OFFLINE'}</Text>
        {driverOnline ? <><Text style={styles.cardSub}>नई Rides और Local Taxi Offers हर 3 सेकंड में Refresh होंगे{driverRideRefreshAt ? ` · Last check: ${driverRideRefreshAt.toLocaleTimeString()}` : ' · Refreshing…'}</Text>{driverRideRefreshError ? <Text style={styles.error}>{driverRideRefreshError}</Text> : null}</> : <Text style={styles.cardSub}>Ride Requests देखने के लिए Online हों।</Text>}
        <Button title={driverOnline ? 'Go Offline' : 'Go Online'} color={driverOnline ? '#B3261E' : GREEN} onPress={() => runBusy(async () => { const next = !driverOnline; await setMyDriverOnline(next); setDriverOnline(next); if (next) await refreshDriverRides(); else { setRoleItems([]); setActiveDriverRides([]); setDriverRideRefreshError(''); } })} />
        <Button title="Refresh ride requests" onPress={() => runBusy(refreshDriverRides)} disabled={!driverOnline} />
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Sharing Seat Requests / शेयरिंग सीट रिक्वेस्ट</Text>
        {pendingSharingRequests.map(request => <View key={request.booking_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{request.pickup} → {request.drop_location}</Text>
          <Text style={styles.cardSub}>Customer: {request.customer_name || 'Customer'} · {request.customer_phone || '—'}</Text>
          <Text style={styles.cardSub}>प्रस्थान: {new Date(request.departure_at).toLocaleString()} · सीट माँगी: {request.seats_booked} · कुल सीट: {request.total_seats} · खाली: {request.available_seats}</Text>
          <Text style={styles.cardSub}>Pickup: {request.pickup_option==='home'?'Home Pickup: '+(request.home_pickup_address||'—'):'Customer खुद Pickup Point पर आएगा'} · Advance: ₹{Number(request.home_pickup_advance||0)} · {request.advance_payment_status||'not_required'}</Text>
          <Text style={styles.cardSub}>पूरी गाड़ी ₹{Number(request.total_route_fare || 0).toFixed(2)} · अनुमानित राशि ₹{Number(request.provisional_amount || 0).toFixed(2)} · अंतिम किराया कटऑफ पर तय होगा</Text>
          <View style={{flexDirection:'row',gap:8}}>
            <View style={{flex:1}}><Button title="Accept" onPress={()=>runBusy(async()=>{await reviewMySharingBooking(request.booking_id,true);try{await startTaxiLocationSharing(request.trip_id);}catch(locationError){Alert.alert('सीट रिक्वेस्ट स्वीकार हुई',`Sharing booking स्वीकार हुई, लेकिन Live Location permission नहीं मिली: ${locationError?.message||locationError}`);}setPendingSharingRequests(await getMyPendingSharingRequests()||[]);setSharingDriverTrips(await getMySharingTrips()||[]);setSharingHomePickupAdvances(await getMySharingHomePickupAdvances()||[]);Alert.alert('स्वीकार हुआ','ग्राहक की सीट रिक्वेस्ट स्वीकार कर दी गई।');})}/></View>
            <View style={{flex:1}}><Button title="Reject" color="#B3261E" onPress={()=>runBusy(async()=>{await reviewMySharingBooking(request.booking_id,false);setPendingSharingRequests(await getMyPendingSharingRequests()||[]);setSharingDriverTrips(await getMySharingTrips()||[]);Alert.alert('अस्वीकार हुआ','सीटें फिर उपलब्ध कर दी गई हैं।');})}/></View>
          </View>
        </View>)}
        {!pendingSharingRequests.length ? <Text style={styles.empty}>कोई Pending Sharing Seat Request नहीं है।</Text> : null}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Home Pickup Requests / घर से Pickup की मंजूरी</Text>
        {pendingHomePickupRequests.map(item=><View key={item.booking_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.customer_name||'Customer'} · {item.pickup} → {item.drop_location}</Text>
          <Text style={styles.cardSub}>घर का पता: {item.home_pickup_address} · मोबाइल: {item.customer_phone||'—'} · सीटें: {item.seats_booked} · प्रस्थान: {new Date(item.departure_at).toLocaleString()}</Text>
          <Text style={styles.cardSub}>Home Pickup स्वीकार करने पर ₹100 एडवांस कुल किराये में एडजस्ट होगा। दूरी का चार्ज Pickup Point से घर तक आने-जाने की दूरी पर लगेगा।</Text>
          <View style={{flexDirection:'row',gap:8}}>
            <View style={{flex:1}}><Button title="Home Pickup Accept" onPress={()=>runBusy(async()=>{await decideMySharingHomePickup(item.booking_id,true);setPendingHomePickupRequests(await getMyPendingHomePickupRequests()||[]);setSharingHomePickupAdvances(await getMySharingHomePickupAdvances()||[]);Alert.alert('Home Pickup स्वीकार','ड्राइवर ने घर से लेने की मंजूरी दे दी।');})}/></View>
            <View style={{flex:1}}><Button title="Home Pickup Reject" color="#B3261E" onPress={()=>runBusy(async()=>{await decideMySharingHomePickup(item.booking_id,false);setPendingHomePickupRequests(await getMyPendingHomePickupRequests()||[]);Alert.alert('Home Pickup अस्वीकार','सीट बुकिंग बनी रहेगी। ग्राहक सामान्य Pickup Point पर आएगा; Home Pickup एडवांस/चार्ज नहीं लगेगा।');})}/></View>
          </View>
        </View>)}
        {!pendingHomePickupRequests.length?<Text style={styles.empty}>कोई Home Pickup मंजूरी Pending नहीं है।</Text>:null}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Home Pickup Advance / ₹100 एडवांस</Text>
        {sharingHomePickupAdvances.map(item=><View key={item.booking_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{item.customer_name||'Customer'} · {item.pickup} → {item.drop_location}</Text>
          <Text style={styles.cardSub}>घर का पता: {item.home_pickup_address} · मोबाइल: {item.customer_phone||'—'} · ₹{Number(item.advance_amount||100)} एडवांस अभी Pending</Text>
          <View style={{flexDirection:'row',gap:8}}>
            <View style={{flex:1}}><Button title="Cash ₹100 प्राप्त" onPress={()=>runBusy(async()=>{await confirmSharingHomePickupAdvance(item.booking_id,'cash');setSharingHomePickupAdvances(await getMySharingHomePickupAdvances()||[]);Alert.alert('Advance दर्ज','₹100 Cash advance प्राप्त होना दर्ज हो गया।');})}/></View>
            <View style={{flex:1}}><Button title="UPI ₹100 प्राप्त" color={ORANGE} onPress={()=>runBusy(async()=>{await confirmSharingHomePickupAdvance(item.booking_id,'upi_manual');setSharingHomePickupAdvances(await getMySharingHomePickupAdvances()||[]);Alert.alert('Advance दर्ज','₹100 UPI advance प्राप्त होना दर्ज हो गया।');})}/></View>
          </View>
        </View>)}
        {!sharingHomePickupAdvances.length?<Text style={styles.empty}>कोई Home Pickup Advance Pending नहीं है।</Text>:null}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी Active Rides / Active rides</Text>
        {activeDriverRides.map(ride => <View key={`active-${ride.id}`} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{ride.pickup} → {ride.drop_location}</Text>
          <Text style={styles.cardSub}>Status: {ride.status} · {ride.booking_type}</Text>{ride.fare_snapshot?.round_trip?<Text style={styles.cardSub}>{lang==='hi'?'आना-जाना':'Round Trip'} · {lang==='hi'?'वापसी':'Return'}: {new Date(ride.fare_snapshot.round_trip.return_at).toLocaleString()} · ₹{Number(ride.fare_snapshot.round_trip.outbound_fare).toFixed(2)} + ₹{Number(ride.fare_snapshot.round_trip.return_fare).toFixed(2)}</Text>:null}
          {['accepted','driver_arriving','ongoing'].includes(ride.status) ? <Text style={styles.cardSub}>{sharingLocationBookingIds.includes(ride.id) ? '● Live GPS चालू है — ग्राहक को Satellite Map पर दिख रही है।' : 'Live GPS अपने-आप चालू की जा रही है। Location permission आवश्यक है।'}</Text> : null}
          {ride.status === 'driver_arriving' ? <>
            <Text style={styles.cardSub}>ग्राहक अपने Devbhoomi Safar App में Ride Start OTP बनाएगा। ग्राहक से OTP लेकर यहाँ दर्ज करें।</Text>
            <TextInput fieldTitle={lang==='hi'?"राइड शुरू करने का OTP":"Ride start OTP"} style={styles.input} keyboardType="number-pad" maxLength={6} placeholder={lang==='hi'?"ग्राहक का 6 अंकों का OTP":"Customer’s 6-digit OTP"} value={form[`ride_start_otp_${ride.id}`]||''} onChangeText={v=>update(`ride_start_otp_${ride.id}`,v.replace(/\D/g,'').slice(0,6))}/>
            <Button title="OTP सत्यापित करके Ride शुरू करें" onPress={()=>runBusy(async()=>{await verifyTaxiRideStartOtp(ride.id,form[`ride_start_otp_${ride.id}`]);await refreshDriverRides();Alert.alert('Ride शुरू हो गई','ग्राहक का Ride OTP सही है।');})}/>
          </> : null}
          {nextStatus[ride.status] ? <Button title={statusLabel[ride.status]} onPress={() => Alert.alert(statusLabel[ride.status],ride.status === 'ongoing' ? 'क्या ग्राहक की यात्रा पूरी हो गई है? Complete करने के बाद Live Location बंद हो जाएगी।' : 'क्या आप Pickup के लिए निकल रहे हैं?', [{ text: 'वापस', style: 'cancel' }, { text: 'पुष्टि करें', onPress: () => runBusy(async () => { await updateTaxiRideStatus(ride.id, nextStatus[ride.status]); if (nextStatus[ride.status] === 'completed') await stopTaxiLocationSharing(ride.id); await refreshDriverRides(); Alert.alert('Ride status updated', `नई स्थिति: ${nextStatus[ride.status]}`); }) }])} /> : null}
        </View>)}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी Sharing Taxi Trips / My Sharing Trips</Text>
        {sharingDriverTrips.map(trip => <View key={`sharing-${trip.trip_id}`} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{trip.pickup} → {trip.drop_location}</Text>
          {trip.round_trip_link?<Text style={styles.cardSub}>{trip.round_trip_leg==='outbound'?'Round Trip · Outbound':'Round Trip · Return'} · Return: {new Date(trip.round_trip_link.return_at).toLocaleString()}</Text>:null}
          <Text style={styles.cardSub}>Pickup Area: {trip.pickup_district || '—'} · {trip.pickup_locality || '—'} · Departure: {new Date(trip.departure_at).toLocaleString()} · Status: {trip.trip_status}</Text>
          <Text style={styles.cardSub}>कुल सीट: {trip.total_seats} · भरी: {trip.total_seats - trip.available_seats} · खाली: {trip.available_seats} · Whole route fare: ₹{Number(trip.total_route_fare || 0).toFixed(2)}</Text>{trip.original_route_fare != null ? <Text style={styles.cardSub}>Original Route Fare: ₹{Number(trip.original_route_fare).toFixed(2)} · Discount: {Number(trip.discount_percent || 0)}% (₹{Number(trip.discount_amount || 0).toFixed(2)}) · Final Route Fare: ₹{Number(trip.total_route_fare || 0).toFixed(2)}</Text> : null}
          <Text style={styles.cardSub}>Fare cutoff: {trip.fare_cutoff_at ? new Date(trip.fare_cutoff_at).toLocaleString() : '—'} · {trip.fare_locked_at ? `Final: ₹${trip.fare_per_seat}/seat (${trip.fare_locked_seats || 0} seats)` : 'Final per-seat fare will be locked using confirmed seats at cutoff.'}</Text>
          <Text style={styles.cardSub}>Confirmed passengers: {trip.confirmed_bookings || 0} · Cancelled bookings: {trip.cancelled_bookings || 0} · Released seats: {trip.cancelled_seats || 0}</Text>
          {Number(trip.driver_cancellation_penalty || 0) > 0 ? <Text style={styles.cardSub}>Emergency cancellation penalty: ₹{Number(trip.driver_cancellation_penalty).toFixed(2)} · अगली Payout से बाकी: ₹{Number(trip.driver_penalty_outstanding || 0).toFixed(2)} · कारण: {trip.driver_cancellation_reason || '—'}</Text> : null}
          {trip.trip_status === 'scheduled' ? <>
            <Button title="Pickup पर पहुँच गया / Mark Arrived" color={ORANGE} onPress={() => runBusy(async () => { await markMySharingDriverArrived(trip.trip_id); const rows=await getMySharingTrips(); setSharingDriverTrips(rows||[]); Alert.alert('Arrival दर्ज','Driver की Arrival समय सहित दर्ज हो गई।'); })} />
            <Button title="Start Sharing Trip" onPress={() => runBusy(async () => { await updateMySharingTripStatus(trip.trip_id,'started'); const rows=await getMySharingTrips(); setSharingDriverTrips(rows||[]); Alert.alert('Trip started','Sharing trip शुरू हो गई।'); })} />
            <Button title="Emergency Cancel Sharing Trip" color="#B3261E" onPress={() => Alert.alert('केवल वास्तविक Emergency में', 'Driver cancellation पर Confirmed Bookings की कुल राशि का 70% Penalty लगेगी। यह penalty अगली Payout / Settlement से adjust होगी; कोई Security Deposit नहीं काटा जाएगा। Emergency का कारण चुनें:', [{text:'Medical Emergency',onPress:()=>runBusy(async()=>{await cancelMySharingTripEmergency(trip.trip_id,'Medical emergency');const rows=await getMySharingTrips();setSharingDriverTrips(rows||[]);})},{text:'Vehicle Breakdown / Accident',onPress:()=>runBusy(async()=>{await cancelMySharingTripEmergency(trip.trip_id,'Vehicle breakdown or accident');const rows=await getMySharingTrips();setSharingDriverTrips(rows||[]);})},{text:'Family / Personal Emergency',onPress:()=>runBusy(async()=>{await cancelMySharingTripEmergency(trip.trip_id,'Family or personal emergency');const rows=await getMySharingTrips();setSharingDriverTrips(rows||[]);})},{text:'वापस',style:'cancel'}])} />
          </> : null}
          {trip.trip_status === 'started' ? <>
            <EmergencyButton lang={lang} active={localEmergency.active === `driver:${trip.trip_id}`} disabled={localEmergency.active !== null && localEmergency.active !== `driver:${trip.trip_id}`} onPress={() => localEmergency.press(`driver:${trip.trip_id}`, () => Alert.alert('Driver Emergency SOS', 'केवल वास्तविक आपातकाल में SOS भेजें। Server आपके Login और Sharing Trip की पुष्टि करेगा। 112 पर कॉल भी करें।', [{ text:'वापस', style:'cancel' }, { text:'SOS भेजें और 112 डायल करें', style:'destructive', onPress:() => sendEmergencyIncident(trip.trip_id) }], {cancelable:false}))} />
            <Button title="Complete Sharing Trip" onPress={() => runBusy(async () => { await updateMySharingTripStatus(trip.trip_id,'completed'); await stopTaxiLocationSharing(trip.trip_id); const rows=await getMySharingTrips(); setSharingDriverTrips(rows||[]); Alert.alert('Trip completed','Sharing trip पूरी हो गई।'); })} />
          </> : null}
        </View>)}
        {!sharingDriverTrips.length ? <Text style={styles.empty}>अभी आपकी कोई Sharing Taxi Trip नहीं है।</Text> : null}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>नई उपलब्ध Rides / Open rides</Text>
        {roleItems.map(ride => <View key={ride.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{ride.pickup} → {ride.drop_location}</Text>
          <Text style={styles.cardSub}>{ride.booking_type} · {ride.vehicle_category || 'Any matching vehicle'} · {ride.scheduled_at}</Text>
          <Text style={styles.cardSub}>Fare estimate: ₹{ride.fare_quote ?? '—'}</Text>{ride.fare_snapshot?.round_trip?<Text style={styles.cardSub}>{lang==='hi'?'आना-जाना':'Round Trip'} · {lang==='hi'?'वापसी':'Return'}: {new Date(ride.fare_snapshot.round_trip.return_at).toLocaleString()} · ₹{Number(ride.fare_snapshot.round_trip.outbound_fare).toFixed(2)} + ₹{Number(ride.fare_snapshot.round_trip.return_fare).toFixed(2)}</Text>:null}
          {ride.booking_type==='local' && ride.offer_expires_at ? <Text style={styles.cardSub}>आपका 30-second offer · समय शेष: {Math.max(0,Math.ceil((Date.parse(ride.offer_expires_at)-dispatchNow)/1000))} सेकंड · Pickup जिला: {ride.pickup_district || ride.fare_snapshot?.district || '—'}</Text> : null}
          <View style={{flexDirection:'row',gap:8}}>
            <View style={{flex:1}}><Button title="Accept Ride" onPress={() => runBusy(async () => {
              const acceptance = await acceptTaxiBooking(ride.id);
              await refreshDriverRides();
              if (acceptance?.fare_confirmation_required) {
                Alert.alert('Customer Fare Confirmation Pending',`आपका RTO Fare ₹${acceptance.proposed_fare} Customer को भेजा गया है। Customer की मंजूरी मिलने तक Ride final नहीं होगी।`);
                return;
              }
              try { await startTaxiLocationSharing(ride.id); }
              catch(locationError) { Alert.alert('Ride स्वीकार हुई',`Ride assign हो गई है, लेकिन Live Location permission नहीं मिली: ${userErrorMessage(locationError,lang)}`); return; }
              Alert.alert('Ride accepted','यह ride assign हुई और Live Location चालू है।');
            })} /></View>
            {ride.booking_type==='local' ? <View style={{flex:1}}><Button title="Pass / छोड़ें" color="#B3261E" onPress={() => runBusy(async() => { await passTaxiBooking(ride.id); await refreshDriverRides(); })} /></View> : null}
          </View>
        </View>)}
        {!roleItems.length && !activeDriverRides.length ? <Text style={styles.empty}>अभी कोई उपलब्ध या Active ride नहीं है।</Text> : null}
      </>;
    }
    if (page === 'documents' && role === 'driver') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरे ड्राइवर दस्तावेज़ / My Driver Documents</Text>
        <Text style={styles.cardSub}>दस्तावेज़ प्रकार चुनें। Masked Aadhaar Card (पहले 8 अंक छिपे हुए), Driving Licence, Vehicle RC, Pollution Certificate, Insurance, Fitness Certificate, Taxi / Commercial Permit और Live Photo की नवीनतम कॉपी Devbhoomi Safar से स्वीकृत होनी चाहिए। Aadhaar नंबर अलग से टाइप न करें। Approved Driver इनमें से कोई दस्तावेज़ दोबारा जमा करेगा, तो सुरक्षा के लिए उसकी Profile Pending और Offline हो जाएगी; Devbhoomi Safar की नई मंज़ूरी के बाद ही वह फिर Online हो सकेगा।</Text>
        <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}>{[['identity','Aadhaar Card'],['license','Driving Licence'],['rc','Vehicle RC'],['pollution','Pollution Certificate'],['insurance','Insurance'],['fitness','Vehicle Fitness Certificate'],['permit','Taxi / Commercial Permit'],['live_photo','Live Photo']].map(([v,label]) => <Button key={v} title={label} color={documentType===v?GREEN:'#173B8F'} onPress={() => { setDocumentType(v); setSelectedDriverDocument(null); setSelectedVehicleDocumentId(''); setDriverDocumentExpiry(''); }} />)}</View>
        {['rc','pollution','insurance','fitness','permit'].includes(documentType) ? <View style={styles.fieldWrap}>
          <Text style={styles.fieldLabel}>किस वाहन का {documentType.toUpperCase()} दस्तावेज़ है? (अनिवार्य)</Text>
          {(ownedVehicles || []).map(vehicle => <Button key={vehicle.id} title={`${selectedVehicleDocumentId===vehicle.id?'✓ ':''}${vehicle.registration_number || vehicle.make_model || vehicle.category || 'Vehicle'}`} color={selectedVehicleDocumentId===vehicle.id?GREEN:'#173B8F'} onPress={() => { if(selectedVehicleDocumentId!==vehicle.id){setSelectedVehicleDocumentId(vehicle.id);setSelectedDriverDocument(null);setDriverDocumentExpiry('');} }} />)}
          {!ownedVehicles?.length ? <Text style={styles.cardSub}>पहले अपना वाहन जोड़ें और Devbhoomi Safar से उसकी जाँच कराएँ।</Text> : null}
        </View> : null}
        {['license','insurance','pollution','fitness','permit'].includes(documentType) ? <View style={styles.fieldWrap}><Text style={styles.fieldLabel}>दस्तावेज़ की समाप्ति तारीख (अनिवार्य)</Text>{Platform.OS==='android'?<TouchableOpacity style={[styles.input,{justifyContent:'center'}]} onPress={()=>runBusy(()=>openNativeDateTimePicker('driverDocumentExpiry',driverDocumentExpiry,true,(_key,value)=>setDriverDocumentExpiry(value)))}><Text style={styles.cardTitle}>{driverDocumentExpiry?driverDocumentExpiry.split('-').reverse().join('/'):'📅 तारीख चुनें'}</Text></TouchableOpacity>:<TextInput style={styles.input} value={driverDocumentExpiry} onChangeText={setDriverDocumentExpiry} placeholder={lang==='hi'?"YYYY-MM-DD (जैसे: 2027-03-31)":"YYYY-MM-DD (e.g. 2027-03-31)"} placeholderTextColor={FORM_HINT_COLOR}/>}</View>:null}
        {documentType === 'live_photo' ? <Button title="कैमरा खोलकर Live Photo लें" onPress={async () => { const permission = await ImagePicker.requestCameraPermissionsAsync(); if (!permission.granted) throw new Error('Live Photo के लिए Camera permission जरूरी है।'); const shot = await ImagePicker.launchCameraAsync({ mediaTypes:['images'], quality:0.8 }); if (!shot.canceled && shot.assets?.[0]) setSelectedDriverDocument({ ...shot.assets[0], name:`driver-live-photo-${Date.now()}.jpg` }); }} /> : documentType === 'rc' ? <View style={{flexDirection:'row',flexWrap:'wrap',gap:8}}><Button title="कैमरा से RC फोटो लें" onPress={async () => { const permission = await ImagePicker.requestCameraPermissionsAsync(); if (!permission.granted) throw new Error('RC फोटो लेने के लिए Camera permission जरूरी है।'); const shot = await ImagePicker.launchCameraAsync({ mediaTypes:['images'], allowsEditing:true, quality:0.85 }); if (!shot.canceled && shot.assets?.[0]) setSelectedDriverDocument({ ...shot.assets[0], name:`vehicle-rc-${Date.now()}.jpg` }); }} /><Button title="Gallery से RC चुनें" color="#4267A5" onPress={async () => { const permission = await ImagePicker.requestMediaLibraryPermissionsAsync(); if (!permission.granted) throw new Error('Gallery permission जरूरी है।'); const picked = await ImagePicker.launchImageLibraryAsync({ mediaTypes:['images'], allowsEditing:true, quality:0.85 }); if (!picked.canceled && picked.assets?.[0]) setSelectedDriverDocument({ ...picked.assets[0], name:`vehicle-rc-${Date.now()}.jpg` }); }} /></View> : <Button title="PDF / JPG / PNG दस्तावेज़ चुनें" onPress={async () => { const picked = await DocumentPicker.getDocumentAsync({type:['application/pdf','image/jpeg','image/png','image/webp'],copyToCacheDirectory:true,multiple:false}); if (!picked.canceled && picked.assets?.[0]) { const asset = picked.assets[0]; if (asset.size && asset.size > 10 * 1024 * 1024) { Alert.alert('फाइल बहुत बड़ी है', 'कृपया 10 MB से छोटी PDF/JPG/PNG फाइल चुनें।'); return; } setSelectedDriverDocument(asset); } }} />}
        {documentType === 'rc' ? <Text style={styles.cardSub}>RC फोटो से Android पर Google ML Kit OCR Registration Number और Seating Capacity के सुझाव निकालेगा। फोटो से निकली जानकारी केवल जाँच में मदद करेगी। RC की अंतिम पुष्टि Devbhoomi Safar करेगा।</Text> : null}
        {selectedDriverDocument ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}><Text style={styles.cardTitle}>{selectedDriverDocument.name}</Text><Text style={styles.cardSub}>{Math.round((selectedDriverDocument.size||0)/1024)} KB · Max 10 MB</Text><Button title="Devbhoomi Safar को जाँच के लिए भेजें" onPress={() => runBusy(async () => { let ocrData = null;
          if (['rc','pollution','insurance','fitness','permit'].includes(documentType) && !selectedVehicleDocumentId) throw new Error('पहले संबंधित वाहन चुनें।');
          if (documentType === 'rc') {
            try {
              const { default: TextRecognition } = await import('@react-native-ml-kit/text-recognition');
              const recognized = await TextRecognition.recognize(selectedDriverDocument.uri);
              const rawText = String(recognized?.text || '').slice(0, 20000);
              ocrData = { rawText, ...extractRcOcrFields(rawText), engine: 'google_mlkit_on_device' };
            } catch (ocrError) {
              console.warn('On-device RC OCR failed; document will still be sent for manual Admin review.', ocrError);
            }
          }
          await uploadMyDriverDocument({uri:selectedDriverDocument.uri,fileName:selectedDriverDocument.name,documentType,vehicleId:['rc','pollution','insurance','fitness','permit'].includes(documentType)?selectedVehicleDocumentId:null,expiresAt:['license','insurance','pollution','fitness','permit'].includes(documentType)?driverDocumentExpiry:null,ocrData});
          if (documentType === 'rc' && ocrData) {
            Alert.alert('RC OCR सुझाव', 'Registration: ' + (ocrData.registrationNumber || 'नहीं पढ़ा गया') + ' | Passenger Capacity: ' + (ocrData.passengerCapacity || 'नहीं पढ़ी गई') + ' | Devbhoomi Safar अंतिम पुष्टि करेगा।');
          } setSelectedDriverDocument(null); setSelectedVehicleDocumentId(''); const rows=await getMyDriverDocuments(); setRoleItems(rows||[]); setDriverDocumentRows(rows||[]); Alert.alert('दस्तावेज़ भेज दिया','आपका दस्तावेज़ Devbhoomi Safar को जाँच के लिए भेज दिया गया है।'); })} /></View> : null}
        <Button title="दस्तावेज़ स्थिति देखें / Refresh document status" onPress={() => runBusy(async () => { const rows = await getMyDriverDocuments(); setRoleItems(rows || []); setDriverDocumentRows(rows || []); })} />
        {driverDocumentRows.map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{DRIVER_DOCUMENT_LABELS[row.document_type] || row.document_type}</Text>{row.vehicle_id?<Text style={styles.cardSub}>वाहन: {ownedVehicles.find(vehicle=>vehicle.id===row.vehicle_id)?.registration_number || 'संबंधित वाहन रिकॉर्ड जाँचें'}</Text>:null}
          <Text style={styles.cardSub}>स्थिति / Status: {row.review_status === 'approved' ? 'Approved / स्वीकृत' : row.review_status === 'rejected' ? 'Rejected / अस्वीकृत — नई कॉपी जमा करें' : 'Pending / जाँच बाकी'}</Text>
          {row.expires_at ? <Text style={styles.cardSub}>Expiry: {row.expires_at}</Text> : null}
          {row.review_note ? <Text style={[styles.cardSub,{color:'#B3261E'}]}>Devbhoomi Safar की ओर से कारण: {publicBrandMessage(row.review_note)}</Text> : null}
          <Text style={styles.cardSub}>{row.created_at ? new Date(row.created_at).toLocaleString() : ''}</Text>
        </View>)}
        {!driverDocumentRows.length ? <Text style={styles.empty}>अभी कोई दस्तावेज़ जमा नहीं है। ऊपर से PDF/JPG/PNG/WEBP चुनकर Devbhoomi Safar को जाँच के लिए भेजें।</Text> : null}
      </>;
    }
    if (page === 'bookings' && role === 'driver') {
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी पूरी Ride History / My Ride History</Text>
        <Button title="Ride History लोड करें / Load history" onPress={() => runBusy(async () => {
          const rows = await getMyDriverBookingHistory(); setRoleItems(rows || []);
        })} />
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Payment Transactions ({partnerFinancialHistory.payments?.length || 0})</Text>
          {(partnerFinancialHistory.payments || []).map(item => <Text key={item.id} style={styles.cardSub}>{item.purpose} · ₹{Number(item.amount || 0).toFixed(2)} · {item.status} · {item.created_at ? new Date(item.created_at).toLocaleDateString() : ''}</Text>)}
          <Text style={styles.cardTitle}>Penalty / Payout Ledger ({partnerFinancialHistory.ledger?.length || 0})</Text>
          {(partnerFinancialHistory.ledger || []).filter(item => !String(item.entry_type || '').includes('security_deposit')).map(item => <Text key={item.id} style={styles.cardSub}>{item.description} · ₹{Number(item.amount || 0).toFixed(2)} · {item.entry_type} · {item.created_at ? new Date(item.created_at).toLocaleDateString() : ''}</Text>)}
          {!(partnerFinancialHistory.payments || []).length && !(partnerFinancialHistory.ledger || []).length ? <Text style={styles.cardSub}>अभी कोई Payment Transaction या Penalty Ledger Entry उपलब्ध नहीं है। यह Bank Settlement का प्रमाण नहीं है।</Text> : null}
        </View>
        {roleItems.map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{row.pickup} → {row.drop_location}</Text>
          <Text style={styles.cardSub}>{row.booking_type} · {row.vehicle_category || '—'} · {row.status}</Text>
          <Text style={styles.cardSub}>समय: {row.scheduled_at ? new Date(row.scheduled_at).toLocaleString() : '—'}</Text>
          <Text style={styles.cardSub}>किराया: ₹{row.final_fare ?? row.fare_quote ?? '—'}</Text>
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>अभी कोई Ride History लोड नहीं हुई।</Text> : null}
      </>;
    }
    if (page === 'earnings' && role === 'driver') {
      const completedEarningRows = (roleItems || []).filter(row => row.status === 'completed');
      const completedSharingRows = (sharingDriverTrips || []).filter(row => row.trip_status === 'completed');
      const sharingGross = row => Number(row.booked_seats || 0) * Number(row.fare_per_seat || 0);
      const now = new Date();
      const todayKey = now.toDateString();
      const weekStart = new Date(now); weekStart.setDate(now.getDate() - 6); weekStart.setHours(0,0,0,0);
      const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
      const fareOf = row => Number(row.final_fare ?? row.fare_quote ?? 0);
      const todayGross = completedEarningRows.filter(row => row.scheduled_at && new Date(row.scheduled_at).toDateString() === todayKey).reduce((sum,row) => sum + fareOf(row),0);
      const weekGross = completedEarningRows.filter(row => row.scheduled_at && new Date(row.scheduled_at) >= weekStart).reduce((sum,row) => sum + fareOf(row),0);
      const monthGross = completedEarningRows.filter(row => row.scheduled_at && new Date(row.scheduled_at) >= monthStart).reduce((sum,row) => sum + fareOf(row),0);
      const sharingTodayGross = completedSharingRows.filter(row => row.departure_at && new Date(row.departure_at).toDateString() === todayKey).reduce((sum,row) => sum + sharingGross(row),0);
      const sharingWeekGross = completedSharingRows.filter(row => row.departure_at && new Date(row.departure_at) >= weekStart).reduce((sum,row) => sum + sharingGross(row),0);
      const sharingMonthGross = completedSharingRows.filter(row => row.departure_at && new Date(row.departure_at) >= monthStart).reduce((sum,row) => sum + sharingGross(row),0);
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>मेरी कमाई / My Earnings</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Local Taxi Dispatch Performance / लोकल टैक्सी ऑफर रिकॉर्ड</Text>
          <Button title="Dispatch Stats Refresh करें" onPress={() => runBusy(async() => { const stats=await getMyLocalTaxiDispatchStats(); setDriverDispatchStats(stats || null); })} />
          {driverDispatchStats ? <>
            <Text style={styles.cardSub}>Accepted Rides: {driverDispatchStats.accepted_rides || 0}</Text>
            <Text style={styles.cardSub}>Passed Offers: {driverDispatchStats.passed_offers || 0}</Text>
            <Text style={styles.cardSub}>Timed Out Offers: {driverDispatchStats.timed_out_offers || 0}</Text>
            <Text style={styles.cardSub}>Total Offers: {driverDispatchStats.total_offers || 0}</Text>
          </> : <Text style={styles.cardSub}>अपना Local Taxi offer record देखने के लिए Refresh दबाएँ।</Text>}
          <Text style={styles.cardSub}>ये आँकड़े Local Taxi dispatch के हैं; Sharing और Outstation Personal इसमें शामिल नहीं हैं।</Text>
        </View>
        <Button title="कमाई का हिसाब देखें / Refresh earnings" onPress={() => runBusy(async () => {
          const [summary, sharingRows] = await Promise.all([getMyDriverEarnings(), getMySharingTrips()]); setRoleItems(summary.rows || []); setSharingDriverTrips(sharingRows || []);
          const completedShared = (sharingRows || []).filter(row => row.trip_status === 'completed');
          const sharedGross = completedShared.reduce((sum,row) => sum + Number(row.booked_seats || 0) * Number(row.fare_per_seat || 0), 0);
          Alert.alert('Completed rides', `${summary.completedRides} Taxi rides\nTaxi gross: ₹${summary.grossCompletedFare}\nSharing gross: ₹${sharedGross.toFixed(2)}`);
        })} />
        <Button title="Payment History / Penalty Ledger देखें" onPress={() => runBusy(async () => { const history = await getMyPartnerFinancialHistory(); setPartnerFinancialHistory(history || { ledger: [], payments: [] }); })} />
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Taxi Gross · आज: ₹{todayGross.toFixed(2)} · 7 दिन: ₹{weekGross.toFixed(2)} · महीना: ₹{monthGross.toFixed(2)}</Text>
          <Text style={styles.cardSub}>Sharing Taxi Gross · आज: ₹{sharingTodayGross.toFixed(2)} · 7 दिन: ₹{sharingWeekGross.toFixed(2)} · महीना: ₹{sharingMonthGross.toFixed(2)}</Text>
          <Text style={styles.cardSub}>Sharing राशि केवल Completed Trips की confirmed seats × प्रति सीट किराया है। Taxi राशि अधिकतम 100 हाल की completed rides पर आधारित है। दोनों Gross अनुमान हैं; Commission, वास्तविक Bank Payout और Settlement इसमें शामिल नहीं हैं। Sharing Trip की राशि booking data से निकाली गई है, gateway से भुगतान सत्यापित नहीं।</Text>
        </View>
        {roleItems.map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{row.pickup} → {row.drop_location}</Text>
          <Text style={styles.cardSub}>{row.scheduled_at ? new Date(row.scheduled_at).toLocaleDateString() : ''} · ₹{row.final_fare ?? row.fare_quote ?? 0}</Text>
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>कमाई देखने के लिए ऊपर Refresh दबाएँ।</Text> : null}
      </>;
    }
    if (page === 'earnings' && role === 'hotel') {
      const activeHotelBookings = (roleItems || []).filter(row => !['cancelled','rejected','expired'].includes(String(row.booking_status || '').toLowerCase()));
      const grossBooked = activeHotelBookings.reduce((sum,row) => sum + Number(row.total_amount || 0), 0);
      const paidOnline = activeHotelBookings.filter(row => String(row.payment_status || '').toLowerCase() === 'paid')
        .reduce((sum,row) => sum + Number(row.total_amount || 0), 0);
      const now = new Date();
      const todayKey = now.toDateString();
      const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
      const bookingGross = row => Number(row.total_amount || 0);
      const todayHotelGross = activeHotelBookings.filter(row => row.created_at && new Date(row.created_at).toDateString() === todayKey).reduce((sum,row) => sum + bookingGross(row),0);
      const monthHotelGross = activeHotelBookings.filter(row => row.created_at && new Date(row.created_at) >= monthStart).reduce((sum,row) => sum + bookingGross(row),0);
      const refreshHotelEarnings = () => runBusy(async () => {
        const rows = await getMyHotelOwnerBookings();
        setRoleItems(rows || []);
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>होटल बुकिंग आय का हिसाब / Hotel Booking Summary</Text>
        <Button title="कमाई का हिसाब Refresh करें" onPress={refreshHotelEarnings} />
        <Button title="Payment History / Penalty Ledger देखें" onPress={() => runBusy(async () => { const history = await getMyPartnerFinancialHistory(); setPartnerFinancialHistory(history || { ledger: [], payments: [] }); })} />
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Active Bookings का कुल Gross Amount: ₹{grossBooked.toFixed(2)}</Text>
          <Text style={styles.cardSub}>आज की Booking Gross राशि: ₹{todayHotelGross.toFixed(2)}</Text>
          <Text style={styles.cardSub}>इस महीने की Booking Gross राशि: ₹{monthHotelGross.toFixed(2)}</Text>
          <Text style={styles.cardSub}>Online Paid Amount: ₹{paidOnline.toFixed(2)}</Text>
          <Text style={styles.cardSub}>कुल Active Bookings: {activeHotelBookings.length} · कुल Booking Records: {(roleItems || []).length}</Text>
          <Text style={styles.cardSub}>यह लोड हुए Booking Records के आधार पर Gross Booking Summary है, Bank Payout / Settlement या आपकी अंतिम शुद्ध कमाई नहीं। आज/महीने का हिसाब Booking Created Date से है। Pay-at-hotel रकम को Online Paid में नहीं जोड़ा गया है। Cancelled, Rejected और Expired bookings को Active Gross से हटाया गया है।</Text>
        </View>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Payment Transactions ({partnerFinancialHistory.payments?.length || 0})</Text>
          {(partnerFinancialHistory.payments || []).map(item => <Text key={item.id} style={styles.cardSub}>{item.purpose} · ₹{Number(item.amount || 0).toFixed(2)} · {item.status} · {item.created_at ? new Date(item.created_at).toLocaleDateString() : ''}</Text>)}
          <Text style={styles.cardTitle}>Penalty / Payout Ledger ({partnerFinancialHistory.ledger?.length || 0})</Text>
          {(partnerFinancialHistory.ledger || []).filter(item => !String(item.entry_type || '').includes('security_deposit')).map(item => <Text key={item.id} style={styles.cardSub}>{item.description} · ₹{Number(item.amount || 0).toFixed(2)} · {item.entry_type} · {item.created_at ? new Date(item.created_at).toLocaleDateString() : ''}</Text>)}
          {!(partnerFinancialHistory.payments || []).length && !(partnerFinancialHistory.ledger || []).length ? <Text style={styles.cardSub}>अभी कोई Payment Transaction या Penalty Ledger Entry उपलब्ध नहीं है। यह Bank Settlement का प्रमाण नहीं है।</Text> : null}
        </View>
        {(roleItems || []).map(row => <View key={row.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Booking · {row.booking_status || '—'} · ₹{Number(row.total_amount || 0).toFixed(2)}</Text>
          <Text style={styles.cardSub}>Check-in: {row.check_in || '—'} · Check-out: {row.check_out || '—'} · Rooms: {row.total_rooms ?? '—'}</Text>
          <Text style={styles.cardSub}>Payment: {row.payment_method || '—'} · {row.payment_status || '—'}</Text>
          <Text style={styles.cardSub}>{row.created_at ? new Date(row.created_at).toLocaleString() : ''}</Text>
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>Hotel booking summary देखने के लिए Refresh दबाएँ।</Text> : null}
      </>;
    }
    if (page === 'availability' && role === 'hotel') {
      const selectedRoom = (ownedHotels || []).flatMap(h => (h.hotel_rooms || []).map(r => ({ ...r, hotel_name: h.name, hotel_id: h.id })))
        .find(r => r.id === form.room_id);
      const loadInventory = () => runBusy(async () => {
        if (!form.room_id) throw new Error('पहले कमरा चुनें।');
        const rows = await getMyRoomInventory(form.room_id, form.date || new Date().toISOString().slice(0, 10), 30);
        setRoomInventoryRows(rows || []);
      });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>होटल और कमरा चुनें</Text>
        {(ownedHotels || []).map(h => <View key={h.id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{h.name}</Text>
          {(h.hotel_rooms || []).map(r => <Card key={r.id}
            title={`${roomTypeLabel(r.room_type)} · कुल ${r.total_inventory} कमरे`}
            subtitle={`₹${r.price_per_night || '—'} प्रति रात`}
            icon="🛏️" onPress={() => {
              setForm(old => ({ ...old, hotel_id: h.id, room_id: r.id, date: old.date || new Date().toISOString().slice(0, 10), available_count: String(r.total_inventory) }));
              setRoomInventoryRows([]);
              runBusy(async () => { const rows = await getMyRoomInventory(r.id, new Date().toISOString().slice(0, 10), 30); setRoomInventoryRows(rows || []); });
            }} />)}
        </View>)}
        {selectedRoom ? <>
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>चुना हुआ कमरा: {selectedRoom.room_type}</Text>
          {renderField('date')}
          {renderField('available_count', 'numeric')}
          {renderField('price_override', 'numeric')}
          <Text style={styles.cardSub}>तारीख YYYY-MM-DD में डालें। उपलब्ध कमरों की संख्या 0 से {selectedRoom.total_inventory} के बीच रखें। खाली Price Override का अर्थ सामान्य कमरे का किराया रहेगा।</Text>
          <Button title="इस तारीख की उपलब्धता सेव करें" onPress={submit} />
          <Button title="अगले 30 दिनों की उपलब्धता देखें" onPress={loadInventory} color="#4267A5" />
          <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>अगले 30 दिनों के रिकॉर्ड</Text>
          {roomInventoryRows.length ? roomInventoryRows.map(row => <View key={row.id || row.stay_date} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Text style={styles.cardTitle}>{row.stay_date}</Text>
            <Text style={styles.cardSub}>उपलब्ध कमरे: {row.available_count} {row.price_override != null ? `· विशेष किराया ₹${row.price_override}` : ''}</Text>
          </View>) : <Text style={styles.empty}>इस अवधि में inventory record नहीं मिला। नई तारीख की उपलब्धता ऊपर से सेव करें।</Text>}
        </> : <Text style={styles.empty}>उपलब्धता बदलने के लिए ऊपर किसी कमरे को चुनें।</Text>}
      </>;
    }
    if (page === 'availability') {
      return <View style={styles.infoBox}><Text style={styles.infoText}>{t.coming}</Text></View>;
    }

    if (page === 'reports' && role === 'admin' && adminMenuAllowed('reports')) {
      const loadFinance = () => { if (!adminMenuAllowed('reports')) { Alert.alert('अनुमति नहीं', 'Reports देखने का अधिकार आपके खाते को नहीं है।'); return; } return runBusy(async () => {
        const [rows, dispatchStats] = await Promise.all([
          getAdminTaxiFinanceReport(),
          getAdminLocalTaxiDispatchStats()
        ]);
        setRoleItems(rows || []);
        setAdminLocalTaxiDispatchStats(dispatchStats || []);
      }); };
      const completed = (roleItems || []).filter(row => row.booking_status === 'completed');
      const gross = completed.reduce((sum, row) => sum + Number(row.gross_fare || 0), 0);
      const loadAnalytics = () => {
        if (!adminMenuAllowed('reports')) { Alert.alert('अनुमति नहीं', 'Reports देखने का अधिकार आपके खाते को नहीं है।'); return; }
        const isValidDate = value => {
          if (!/^\d{4}-\d{2}-\d{2}$/.test(String(value || ''))) return false;
          const date = new Date(`${value}T00:00:00+05:30`);
          return Number.isFinite(date.getTime()) && date.toISOString().slice(0,10) === value;
        };
        if (!isValidDate(analyticsFrom) || !isValidDate(analyticsTo) || analyticsTo <= analyticsFrom) {
          Alert.alert('तारीख जाँचें', 'From Date और To Date YYYY-MM-DD में भरें। To Date, From Date से आगे होनी चाहिए।');
          return;
        }
        return runBusy(async () => {
          const from = new Date(`${analyticsFrom}T00:00:00+05:30`).toISOString();
          const to = new Date(`${analyticsTo}T00:00:00+05:30`).toISOString();
          const data = await getAdminCustomerBookingAnalytics(from, to);
          setAdminAnalytics(data || null);
        });
      };
      const analytics = adminAnalytics || {};
      const dispatchTotals = (adminLocalTaxiDispatchStats || []).reduce((totals, row) => ({
        accepted: totals.accepted + Number(row.accepted_rides || 0),
        passed: totals.passed + Number(row.passed_offers || 0),
        timedOut: totals.timedOut + Number(row.timed_out_offers || 0),
        offers: totals.offers + Number(row.total_offers || 0)
      }), { accepted:0, passed:0, timedOut:0, offers:0 });
      return <>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Customer & Booking Analytics / ग्राहक और बुकिंग रिपोर्ट</Text>
        <Text style={styles.cardSub}>तारीख के अनुसार नए ग्राहक और होटल/टैक्सी बुकिंग देखें। तारीख भारत के समय (IST) के अनुसार है।</Text>
        <Text style={styles.fieldLabel}>From Date (YYYY-MM-DD)</Text>
        <TextInput style={styles.input} value={analyticsFrom} onChangeText={setAnalyticsFrom} placeholder={lang==='hi'?"YYYY-MM-DD (पहली तारीख)":"YYYY-MM-DD (start date)"} />
        <Text style={styles.fieldLabel}>To Date (exclusive, YYYY-MM-DD)</Text>
        <TextInput style={styles.input} value={analyticsTo} onChangeText={setAnalyticsTo} placeholder={lang==='hi'?"YYYY-MM-DD (अंतिम सीमा, शामिल नहीं)":"YYYY-MM-DD (end date, exclusive)"} />
        <Button title="ग्राहक और बुकिंग रिपोर्ट देखें / Refresh" onPress={loadAnalytics} />
        {adminAnalytics ? <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>New Customers: {analytics.new_customers ?? 0}</Text>
          <Text style={styles.cardSub}>Unique customers who booked: {analytics.unique_booking_customers ?? 0}</Text>
          <Text style={styles.cardTitle}>Hotel Bookings: {analytics.hotel_total ?? 0}</Text>
          <Text style={styles.cardTitle}>Taxi Bookings: {analytics.taxi_total ?? 0}</Text>
          <Text style={styles.cardSub}>Local: {analytics.taxi_local ?? 0} · Outstation: {analytics.taxi_outstation ?? 0} · Sharing: {analytics.taxi_sharing ?? 0} · Other: {analytics.taxi_other ?? 0}</Text>
          <Text style={styles.cardSub}>Taxi Status: {JSON.stringify(analytics.taxi_status || {})}</Text>
          <Text style={styles.cardSub}>Hotel Status: {JSON.stringify(analytics.hotel_status || {})}</Text>
        </View> : <Text style={styles.empty}>रिपोर्ट देखने के लिए तारीख चुनकर Refresh दबाएँ।</Text>}
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Local Taxi Dispatch Performance / लोकल टैक्सी ऑफर रिपोर्ट</Text>
        <Text style={styles.cardSub}>Admin report permission के अंतर्गत प्रत्येक Driver के accepted rides, pass और timeout offers। ये आँकड़े dispatch attempt records से आते हैं।</Text>
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Dispatch Summary / कुल ऑफर आँकड़े</Text>
          <Text style={styles.cardSub}>कुल ऑफर: {dispatchTotals.offers} · Accepted: {dispatchTotals.accepted} · Passed: {dispatchTotals.passed} · Timeout: {dispatchTotals.timedOut}</Text>
          <Text style={styles.cardTitle}>Driver-wise Dispatch Statistics</Text>
          {(adminLocalTaxiDispatchStats || []).map(row => <View key={row.driver_id} style={{ paddingVertical:8, borderBottomWidth:1, borderBottomColor:'#E4EBF1' }}>
            <Text style={styles.cardTitle}>{row.driver_name || 'Driver'} · {row.driver_id}</Text>
            <Text style={styles.cardSub}>Accepted rides: {row.accepted_rides ?? 0} · Passed: {row.passed_offers ?? 0} · No response / Timeout: {row.timed_out_offers ?? 0} · Total offers: {row.total_offers ?? 0}</Text>
            {row.driver_phone && row.driver_phone !== '—' ? <Text style={styles.cardSub}>Contact: {row.driver_phone}</Text> : null}
          </View>)}
          {!adminLocalTaxiDispatchStats?.length ? <Text style={styles.empty}>अभी Local Taxi dispatch offer records उपलब्ध नहीं हैं।</Text> : null}
        </View>
        <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>Taxi Finance Reports / टैक्सी वित्त रिपोर्ट</Text>
        <Button title="Finance और Dispatch Report Refresh करें" onPress={loadFinance} />
        <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>Completed Taxi Rides: {completed.length}</Text>
          <Text style={styles.cardSub}>Completed Gross Fare: ₹{gross.toFixed(2)}</Text>
          <Text style={styles.cardSub}>यह रिपोर्ट booking/payment records का सार है; इसे Driver Bank Settlement या Company Net Revenue न मानें।</Text>
        </View>
        {(roleItems || []).map(row => <View key={row.booking_id} style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
          <Text style={styles.cardTitle}>{row.pickup || '—'} → {row.drop_location || '—'}</Text>
          <Text style={styles.cardSub}>Status: {row.booking_status} · Driver: {row.driver_name || '—'} · Customer: {row.customer_name || '—'}</Text>
          <Text style={styles.cardSub}>Fare Quote: ₹{row.fare_quote ?? '—'} · Final Fare: ₹{row.final_fare ?? '—'}</Text>
          <Text style={styles.cardSub}>Latest Payment: {row.latest_payment_status || 'No payment record'} · Amount: {row.latest_payment_amount == null ? '—' : `₹${row.latest_payment_amount}`}</Text>
          <Text style={styles.cardSub}>{row.booking_created_at ? new Date(row.booking_created_at).toLocaleString() : ''}</Text>
        </View>)}
        {!roleItems.length ? <Text style={styles.empty}>Report देखने के लिए Refresh दबाएँ।</Text> : null}
      </>;
    }

    if (page === 'approvals' || page === 'users' || page === 'reports' || page === 'documents' || page === 'earnings') {
      return (
        <View style={styles.infoBox}>
          <Text style={styles.infoText}>{t.coming}</Text>
        </View>
      );
    }

    return (
      <View style={styles.infoBox}>
        <Text style={styles.infoText}>{t.coming}</Text>
      </View>
    );
  };

  // The phone dialer is independent of location, the server, and the local siren.
  // A confirmed request is single-flight per account/trip; silencing never cancels it.
  const sendEmergencyIncident = async (tripId = null) => {
    const actor = emergencyIdentity.current;
    const key = `${actor || 'guest'}:${tripId || 'customer'}`;
    try { await Linking.openURL('tel:112'); } catch (_) {
      Alert.alert(t.emergency, lang === 'hi' ? 'कृपया फोन से स्वयं 112 डायल करें।' : 'Please dial 112 manually.');
    }
    if (!actor) { Alert.alert(t.emergency, lang === 'hi' ? 'ऐप में SOS रिकॉर्ड भेजने के लिए लॉगिन आवश्यक है।' : 'Sign in to send an in-app SOS record.'); return; }
    if (emergencyRequests.current.has(key)) return;
    emergencyRequests.current.add(key);
    try {
      let latitude = null, longitude = null, accuracyMeters = null;
      let deadline;
      try {
        const coords = await Promise.race([(async () => {
          const permission = await Location.requestForegroundPermissionsAsync();
          if (permission.status !== 'granted') return null;
          return (await Location.getCurrentPositionAsync({ accuracy:Location.Accuracy.Balanced })).coords;
        })(), new Promise(resolve => { deadline = setTimeout(() => resolve(null), 6000); })]);
        if (coords) { latitude = coords.latitude; longitude = coords.longitude; accuracyMeters = coords.accuracy; }
      } catch (_) {} finally { clearTimeout(deadline); }
      if (emergencyIdentity.current !== actor) throw Error('Session changed');
      if (tripId) {
        const idempotencyKey = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, character => {
          const random = Math.floor(Math.random() * 16);
          return (character === 'x' ? random : ((random & 3) | 8)).toString(16);
        });
        await createDriverSosIncident({ tripId, latitude, longitude, accuracyMeters, note:'Driver initiated SOS from active Sharing Trip', idempotencyKey });
      } else {
        await createCustomerSosIncident({ latitude, longitude, accuracyMeters });
      }
      Alert.alert(t.emergency, lang === 'hi' ? 'SOS रिकॉर्ड सर्वर ने स्वीकार किया। यदि कॉल शुरू नहीं हुई हो तो स्वयं 112 डायल करें।' : 'The server accepted your SOS record. If the call did not start, dial 112 manually.');
    } catch (_) {
      Alert.alert(t.emergency, lang === 'hi' ? 'SOS रिकॉर्ड की पुष्टि नहीं हो सकी। कृपया स्वयं 112 से संपर्क करें।' : 'SOS record could not be confirmed. Please contact 112 directly.');
    } finally { emergencyRequests.current.delete(key); }
  };
  const startCustomerEmergency = () => localEmergency.press('customer', () => Alert.alert(
    t.emergency,
    lang === 'hi' ? 'यदि आप खतरे में हैं तो राष्ट्रीय आपातकालीन नंबर 112 पर कॉल करें।' : 'If you are in danger, call the national emergency number 112.',
    [ { text:lang === 'hi' ? '112 पर कॉल करें' : 'Call 112', onPress:() => sendEmergencyIncident() }, { text:lang === 'hi' ? 'रद्द करें' : 'Cancel', style:'cancel' } ],
    {cancelable:false}
  ));
  const isHome = page === 'home';
  const isPanel = page === 'panel';

  return (
    <DriverFocusContext.Provider value={inputFocus.context}>
    <SafeAreaView style={styles.safe}>
      <StatusBar backgroundColor={premiumActive ? premium.white : (role === 'admin' ? ADMIN_DEEP : DARK)} barStyle={premiumActive ? 'dark-content' : 'light-content'} translucent={false} />
      <KeyboardAvoidingView style={styles.keyboardAvoiding} behavior={Platform.OS === 'ios' ? 'padding' : undefined} keyboardVerticalOffset={Platform.OS === 'ios' ? 8 : 0}>
      <View style={[styles.topBar, role === 'admin' && { backgroundColor:ADMIN_DEEP }]}>
        <TouchableOpacity activeOpacity={0.85} accessibilityRole="button" accessibilityLabel="Devbhoomi Safar" accessibilityHint={lang === 'hi' ? 'देवभूमि सफर का लोगो' : 'Devbhoomi Safar logo'} onPress={async () => {
          if (!isHome) return;
          const now = Date.now();
          const state = adminLogoTapRef.current;
          state.count = now - state.lastAt > 15000 ? 1 : state.count + 1;
          state.lastAt = now;
          if (state.count >= 5) {
            state.count = 0;
            setAdminSecretCode('');
            setAuthPhone('');
            setAuthCode('');
            setOtpSent(false);
            setLoginChallenge(null);
            setOtpCooldown(0);
            go('adminSecret');
          }
        }} hitSlop={{ top: 12, bottom: 12, left: 12, right: 12 }} style={styles.brandLockup}><Image source={require('./assets/logo.png')} style={styles.brandLogo} resizeMode="contain" /><Text style={styles.brandSmall}>Devbhoomi Safar</Text></TouchableOpacity>
      </View>

      <ScrollView key={page === 'declaration' ? `partner-declaration-${declarationRole}-${declarationDoc?.version}-${lang}` : 'main-scroll'} ref={mainScrollRef} contentContainerStyle={[styles.scroll, { flexGrow: 1 }, isHome && { backgroundColor:'#F4F9FD' }, role === 'admin' && { backgroundColor:'#F7FBFE' }]} keyboardShouldPersistTaps="handled" keyboardDismissMode={stableAndroidKeyboard ? 'none' : 'on-drag'} automaticallyAdjustKeyboardInsets={Platform.OS === 'ios'} scrollsChildToFocus={!stableAndroidKeyboard} onLayout={stableAndroidKeyboard ? inputFocus.onLayout : undefined} onScroll={stableAndroidKeyboard ? inputFocus.onScroll : undefined} scrollEventThrottle={stableAndroidKeyboard ? 16 : undefined} onContentSizeChange={stableAndroidKeyboard ? inputFocus.onContentSizeChange : undefined} onScrollBeginDrag={stableAndroidKeyboard ? inputFocus.onScrollBeginDrag : undefined}>
        {role === 'admin' && sessionUser?.id && adminAccess?.active===true && adminMenuAllowed('safety') ? <SosAlarmDuty key={sessionUser.id} userId={sessionUser.id} isSafetyPage={page==='safetyList'} hintId={notificationRows.find(row=>row.entity_type==='sos_incident')?.id} refreshKey={sosMonitorRefreshKey} onOpenSafety={()=>loadAdminSection('safety')} /> : null}
        {localEmergency.active && !(role === 'customer' && page === 'panel' && localEmergency.active === 'customer') && !(role === 'driver' && page === 'rides' && sharingDriverTrips.some(trip => trip.trip_status === 'started' && localEmergency.active === `driver:${trip.trip_id}`)) ? <EmergencyButton lang={lang} active onPress={localEmergency.stop} /> : null}
        {localEmergency.active && localEmergency.soundError ? <Text accessibilityLiveRegion="polite" style={{color:'#B3261E',textAlign:'center',marginBottom:8}}>{lang === 'hi' ? 'Emergency आवाज नहीं बज सकी। फोन की Sound settings जाँचें। 112 सहायता उपलब्ध है।' : 'Emergency sound could not play. Check phone sound settings. 112 assistance remains available.'}</Text> : null}
        <View style={styles.languageRow}>
          {isHome ? <View style={{flexDirection:'row',gap:8,alignItems:'center'}}><TouchableOpacity style={[styles.langButton,{backgroundColor:lang==='hi'?premium.action:'#E8F4FA'}]} onPress={()=>setLang('hi')}><Text style={[styles.langText,{color:lang==='hi'?'#FFFFFF':DARK}]}>हिंदी</Text></TouchableOpacity><TouchableOpacity style={[styles.langButton,{backgroundColor:lang==='en'?premium.action:'#E8F4FA'}]} onPress={()=>setLang('en')}><Text style={[styles.langText,{color:lang==='en'?'#FFFFFF':DARK}]}>English</Text></TouchableOpacity><TouchableOpacity style={{backgroundColor:'#103B5C',paddingHorizontal:12,paddingVertical:9,borderRadius:20}} onPress={()=>go('demoMode')}><Text style={{color:'#FFFFFF',fontWeight:'900'}}>🧪 Demo</Text></TouchableOpacity></View> : <TouchableOpacity style={styles.langButton} onPress={() => setLang(lang === 'hi' ? 'en' : 'hi')} accessibilityRole="button"><Text style={styles.langText}>{t.language}</Text></TouchableOpacity>}
        </View>
        {isHome ? (
          <>
            {(() => {
              const posterSlides = activeAds.flatMap(item => { const visualMedia=(Array.isArray(item.media)?item.media:[]).filter(media=>media.media_url && (media.media_type==='image' || media.media_type==='video' || /^(image|video)\//i.test(String(media.mime_type||'')))); return visualMedia.length ? visualMedia.map(media=>({ad:item,media})) : [{ad:item,media:null}]; });
              const slide = posterSlides.length ? posterSlides[posterAdIndex % posterSlides.length] : null;
              const ad = slide?.ad || null;
              const displayImage = slide?.media || null;
              const posterUrlCandidates = [...new Set([displayImage?.media_url, ad?.image_url].filter(Boolean))];
              const posterUrl = posterUrlCandidates.find(url => !posterImageFailures.includes(url)) || null;
              const posterText = ad?.message || ad?.title || (lang === 'hi' ? 'उत्तराखंड की यात्रा, अब आसान' : 'Uttarakhand travel, made easy');
              return (
                <View accessibilityLabel={lang === 'hi' ? 'विज्ञापन पोस्टर' : 'Advertisement poster'} style={{ marginBottom:12, borderRadius:18, overflow:'hidden', backgroundColor:'#0B3550', borderWidth:1, borderColor:'#2C6687', elevation:4 }}>
                  <Text style={{color:'#FFFFFF',fontSize:10,fontWeight:'900',paddingHorizontal:12,paddingVertical:3}}>{lang==='hi'?'प्रायोजित विज्ञापन':'SPONSORED'}</Text>
                  {displayImage && (displayImage.media_type === 'video' || String(displayImage.mime_type || '').toLowerCase().startsWith('video/')) && displayImage.media_url ? <AdvertisementVideo key={`${ad?.id || 'poster'}:${displayImage.id || displayImage.media_url}`} uri={displayImage.media_url} muted={adMuted || Boolean(localEmergency.active)} onToggleMute={() => adAudioPreference.current?.toggle()} emergencyActive={Boolean(localEmergency.active)} lang={lang} /> : posterUrl ? <AdvertisementImage key={`${ad?.id || 'poster'}:${posterUrl}`} uri={posterUrl} onError={() => { console.warn('Advertisement poster image failed; trying next image source:', ad?.id || ad?.title || 'unknown ad', posterUrl); setPosterImageFailures(current => current.includes(posterUrl) ? current : [...current, posterUrl]); }} /> : <AdvertisementFrame><ImageBackground source={premiumHeroImage} resizeMode="cover" accessibilityLabel={lang === 'hi' ? 'देवभूमि सफर का प्रचार पोस्टर' : 'Devbhoomi Safar promotional poster'} style={{ width:'100%', height:'100%', alignItems:'center', justifyContent:'center', backgroundColor:'#123B59', paddingHorizontal:12, paddingVertical:10 }}><View style={premiumLayout.heroShade} /><Text style={{ color:'#8ED8FF', fontSize:13, fontWeight:'900', letterSpacing:2 }}>UTTARAKHAND • DEV BHOOMI SAFAR</Text><Text style={{ color:'#FFFFFF', fontSize:24, fontWeight:'900', textAlign:'center', marginTop:8 }}>{ad?.title || (lang === 'hi' ? 'देवभूमि सफर' : 'Devbhoomi Safar')}</Text><Text style={{ color:'#FFFFFF', fontSize:15, fontWeight:'800', marginTop:7, textAlign:'center' }}>{lang === 'hi' ? 'आपका अपना उत्तराखंड ट्रैवल प्लेटफॉर्म' : 'Your own Uttarakhand travel platform'}</Text><View style={{ flexDirection:'row', flexWrap:'wrap', justifyContent:'center', marginTop:9 }}><Text style={{ color:'#FFFFFF', backgroundColor:'#F36B12', overflow:'hidden', paddingHorizontal:10, paddingVertical:6, borderRadius:16, fontSize:12, fontWeight:'900', margin:3 }}>{lang === 'hi' ? 'लोकल टैक्सी' : 'LOCAL TAXI'}</Text><Text style={{ color:'#FFFFFF', backgroundColor:'#1D4698', overflow:'hidden', paddingHorizontal:10, paddingVertical:6, borderRadius:16, fontSize:12, fontWeight:'900', margin:3 }}>{lang === 'hi' ? 'आउटस्टेशन' : 'OUTSTATION'}</Text><Text style={{ color:'#FFFFFF', backgroundColor:'#F36B12', overflow:'hidden', paddingHorizontal:10, paddingVertical:6, borderRadius:16, fontSize:12, fontWeight:'900', margin:3 }}>{lang === 'hi' ? 'होटल' : 'HOTEL'}</Text><Text style={{ color:'#FFFFFF', backgroundColor:'#1D4698', overflow:'hidden', paddingHorizontal:10, paddingVertical:6, borderRadius:16, fontSize:12, fontWeight:'900', margin:3 }}>{lang === 'hi' ? 'पार्सल' : 'PARCEL'}</Text></View></ImageBackground></AdvertisementFrame>}
                  <View accessible accessibilityRole="text" accessibilityLabel={posterText} onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - adTickerViewportWidth) > 1) setAdTickerViewportWidth(width); }} style={{ minHeight:34, height:reduceMotion?undefined:34, overflow:'hidden', justifyContent:'center', paddingHorizontal:12, backgroundColor:'#F36B12' }}>
                    {reduceMotion ? <Text importantForAccessibility="no" style={{color:'#FFFFFF',fontSize:14,fontWeight:'900',paddingVertical:5}}>{posterText}</Text> : <Animated.Text importantForAccessibility="no" accessibilityElementsHidden numberOfLines={1} ellipsizeMode="clip" onTextLayout={event => { const lines = event.nativeEvent.lines || []; const width = lines.reduce((max, line) => Math.max(max, Number(line.width) || 0), 0); if (width > 0 && Math.abs(width + 24 - adTickerContentWidth) > 1) setAdTickerContentWidth(width + 24); }} style={{ color:'#FFFFFF', fontSize:14, fontWeight:'900', maxWidth:10000, alignSelf:'flex-start', flexShrink:0, includeFontPadding:false, transform:[{ translateX:adTickerAnim.interpolate({ inputRange:[0,1], outputRange:[adTickerViewportWidth, -Math.max(adTickerContentWidth, 160)] }) }] }}>{`${posterText}     `}</Animated.Text>}
                  </View>

                </View>
              );
            })()}
            {/* Independent middle announcement ticker: kept separate from the poster and bottom ticker. */}
            <View style={premiumLayout.homeAnnouncement}>
              <MaterialCommunityIcons name="bullhorn-outline" size={21} color={premium.sky} style={{marginRight:9}} />
              <View onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - middleTickerViewportWidth) > 1) setMiddleTickerViewportWidth(width); }} style={{ flex:1, overflow:'hidden' }}>
                <Text style={{ color:premium.navy, fontWeight:'800', flex:1, flexShrink:1, flexWrap:'wrap', lineHeight:20 }}>
                  {(() => { const ad = platformAds.length ? (platformAds[platformAdIndex % platformAds.length] || platformAds[0]) : null; return ad ? `${ad.message || ad.title || ''}     ` : (lang === 'hi' ? 'देवभूमि सफर के अपने ऑफर और घोषणाएँ     ' : 'Devbhoomi Safar offers and announcements     '); })()}
                </Text>
              </View>
            </View>
            {/* Taxi promotion is hidden when all taxi services are OFF; it opens the filtered taxi menu, never Local directly. */}
            {(
              <TouchableOpacity activeOpacity={0.9} onPress={async () => { try { const rows = await getPlatformServiceSettings(); setPlatformServices(rows || []); if (!Array.isArray(rows) || !rows.some(row => ['local_taxi','outstation_taxi','sharing_taxi'].includes(row.service_key) && row.enabled === true)) { Alert.alert(lang === 'hi' ? 'टैक्सी सेवा बंद है' : 'Taxi service unavailable', lang === 'hi' ? 'टैक्सी बुकिंग Devbhoomi Safar पर शीघ्र शुरू होगी।' : 'Taxi booking will be available soon on Devbhoomi Safar.'); return; } setRole('customer'); setForm({}); go('taxi'); } catch (e) { Alert.alert(lang === 'hi' ? 'सेवा की स्थिति उपलब्ध नहीं' : 'Service status unavailable', userErrorMessage(e,lang)); } }} style={premiumLayout.taxiPromo}>
                <View style={{ flex:1, paddingRight:8 }}>
                  <Text style={{ color:premium.muted, fontSize:10, fontWeight:'800', letterSpacing:0.3 }}>UTTARAKHAND · DEV BHOOMI SAFAR</Text>
                  <Text style={{ color:premium.navy, fontSize:20, fontWeight:'900', marginTop:1 }}>{lang === 'hi' ? 'टैक्सी बुक करें' : 'Book a Taxi'}</Text>
                  <Text style={{ color:premium.navy, fontSize:13, fontWeight:'800', marginTop:0 }}>{lang === 'hi' ? 'आसानी से और सुरक्षित' : 'Easy and Safe'}</Text>
                  <Text style={{ color:premium.muted, fontSize:11, marginTop:2 }}>{lang === 'hi' ? 'उत्तराखंड की यात्रा, अब आसान' : 'Travel Uttarakhand with ease'}</Text>
                  <View style={{ alignSelf:'flex-start', backgroundColor:premium.action, borderRadius:12, paddingHorizontal:10, paddingVertical:8, marginTop:7 }}>
                    <Text style={{ color:'#FFFFFF', fontSize:10, fontWeight:'900' }}>{lang === 'hi' ? 'Pickup और Destination चुनें  →' : 'Choose pickup and destination  →'}</Text>
                  </View>
                </View>
                <Image source={require('./assets/vehicle3d/car.png')} style={{width:'34%',height:96}} resizeMode="contain" />
              </TouchableOpacity>
            )}
        <View style={premiumLayout.partnerAnnouncement}>
          <Text style={{ color:premium.action, fontWeight:'900', marginRight:9 }}>📢 {lang === 'hi' ? 'विज्ञापन' : 'AD'}</Text>
          <View onLayout={event => { const width = event.nativeEvent.layout.width; if (width > 0 && Math.abs(width - bottomTickerViewportWidth) > 1) setBottomTickerViewportWidth(width); }} style={{ flex:1, overflow:'hidden' }}>
            <Text style={{ color:premium.navy, fontWeight:'700', flex:1, flexShrink:1, flexWrap:'wrap', lineHeight:19 }}>
              {(() => { const ad = partnerAds.length ? (partnerAds[partnerAdIndex % partnerAds.length] || partnerAds[0]) : null; return ad ? `${ad.message || ad.title || ''}     ` : (lang === 'hi' ? 'होटल और टैक्सी पार्टनर के ऑफर यहाँ दिखेंगे     ' : 'Hotel and taxi partner offers will appear here     '); })()}
            </Text>
          </View>
        </View>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'सेवाएँ चुनें' : 'Choose a Service'}</Text>
            <View style={{flexDirection:'row',flexWrap:'wrap',justifyContent:'space-between',alignItems:'stretch',marginBottom:12,rowGap:10,columnGap:8}}>
              {[{key:'local',icon:'🚕',hi:'लोकल टैक्सी',en:'Local Taxi',subHi:'शहर और आसपास की यात्रा',subEn:'City and nearby rides'},{key:'outstation',icon:'🚙',hi:'आउटस्टेशन टैक्सी',en:'Outstation Taxi',subHi:'पर्सनल या शेयरिंग',subEn:'Personal or Sharing'},{key:'hotelService',icon:'🏨',hi:'होटल / होमस्टे',en:'Hotel / Homestay',subHi:'होटल खोजें और कमरे बुक करें',subEn:'Find and book rooms'},{key:'parcel',icon:'📦',hi:'पार्सल बुकिंग',en:'Parcel Booking',subHi:'सामान भेजें और ट्रैक करें',subEn:'Send and track parcels'}].map(item=>{ const itemEnabled = item.key==='local' ? platformServices.some(row=>row.service_key==='local_taxi'&&row.enabled===true) : item.key==='outstation' ? platformServices.some(row=>(row.service_key==='outstation_taxi'||row.service_key==='sharing_taxi')&&row.enabled===true) : item.key==='hotelService' ? platformServices.some(row=>row.service_key==='hotel'&&row.enabled===true) : platformServices.some(row=>row.service_key==='parcel'&&row.enabled===true); return (
                <TouchableOpacity key={item.key} activeOpacity={0.88} onPress={async()=>{try{const rows=await getPlatformServiceSettings();if(!Array.isArray(rows)||!rows.length)throw new Error('सेवा की स्थिति उपलब्ध नहीं है।');setPlatformServices(rows);const enabled=key=>rows.some(row=>row.service_key===key&&row.enabled===true);const allowed=item.key==='local'?enabled('local_taxi'):item.key==='outstation'?(enabled('outstation_taxi')||enabled('sharing_taxi')):item.key==='hotelService'?enabled('hotel'):item.key==='parcel'?enabled('parcel'):false;if(!allowed){Alert.alert(lang==='hi'?'सेवा शीघ्र शुरू होगी':'Coming soon',lang==='hi'?'यह सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।':'This service will be available soon on Devbhoomi Safar.');return;}}catch(e){Alert.alert(lang==='hi'?'सेवा की स्थिति उपलब्ध नहीं':'Service status unavailable',userErrorMessage(e,lang));return;}setRole('customer');setForm({});if(item.key==='hotelService'){try{const rows=await getAvailableHotels();setRemoteItems(rows||[]);}catch(e){setRemoteItems([]);}}go(item.key);}} style={[premiumLayout.homeService,item.key==='hotelService' && {borderColor:'#F4D8B5'}]}>
                   <View style={[premiumLayout.serviceIcon,item.key==='hotelService' && {backgroundColor:premium.accentPale}]}><MaterialCommunityIcons name={premiumIconNames[item.key]} size={28} color={item.key==='hotelService'?premium.action:premium.sky}/></View><View style={{width:'100%'}}><Text style={premiumLayout.homeServiceTitle}>{lang==='hi'?item.hi:item.en}</Text><Text style={premiumLayout.homeServiceSub}>{lang==='hi'?item.subHi:item.subEn}</Text></View><View style={{alignSelf:'flex-end',paddingVertical:4,marginTop:5}}><Text style={premiumLayout.homeServiceAction}>{lang==='hi'?'अभी देखें →':'Explore →'}</Text></View>
                  <View style={{alignSelf:'flex-start',backgroundColor:itemEnabled?'#E8F6EF':'#FFF1E8',borderRadius:10,paddingHorizontal:8,paddingVertical:5,marginTop:7}}><Text style={[premiumLayout.homeServiceStatus,{color:itemEnabled?'#247747':'#B33B12'}]}>{itemEnabled?(lang==='hi'?'Devbhoomi Safar · सेवा उपलब्ध':'DEV BHOOMI SAFAR · AVAILABLE'):(lang==='hi'?'Devbhoomi Safar · शीघ्र शुरू होगी':'DEV BHOOMI SAFAR · COMING SOON')}</Text></View>
                </TouchableOpacity>
              ); })}
            </View>
            <TouchableOpacity activeOpacity={0.88} onPress={async()=>{try{const rows=await getPlatformServiceSettings();setPlatformServices(rows||[]);if(!Array.isArray(rows)||!rows.some(row=>['local_taxi','outstation_taxi','sharing_taxi'].includes(row.service_key)&&row.enabled===true)){Alert.alert(lang==='hi'?'टैक्सी सेवा शीघ्र शुरू होगी':'Taxi service coming soon',lang==='hi'?'टैक्सी बुकिंग Devbhoomi Safar पर शीघ्र शुरू होगी।':'Taxi booking will be available soon on Devbhoomi Safar.');return;}setRole('customer');setForm({});go('taxi');}catch(e){Alert.alert(lang==='hi'?'सेवा उपलब्ध नहीं':'Service unavailable',userErrorMessage(e,lang));}}} style={{backgroundColor:'#FFFFFF',borderRadius:16,borderWidth:1,borderColor:'#DCE8F0',padding:14,marginBottom:14,flexDirection:'row',alignItems:'center',gap:10,elevation:2}}><Text style={{fontSize:25}}>🧭</Text><View style={{flex:1}}><Text style={{color:DARK,fontSize:15,fontWeight:'900'}}>{lang==='hi'?'उत्तराखंड में कहाँ जाना है?':'Where would you like to go in Uttarakhand?'}</Text><Text style={{color:'#61748A',fontSize:11,marginTop:3}}>{lang==='hi'?'Pickup और Destination चुनकर अपनी यात्रा शुरू करें।':'Choose pickup and destination to start your journey.'}</Text></View><Text style={{color:'#214B8D',fontSize:22,fontWeight:'900'}}>›</Text></TouchableOpacity>
            <Text style={[styles.sectionTitle,{marginTop:2}]}>{lang==='hi'?'उत्तराखंड खोजें':'Explore Uttarakhand'}</Text>
            <View style={{flexDirection:'row',gap:9,marginBottom:14}}>
              <TouchableOpacity activeOpacity={0.88} onPress={async()=>{try{const rows=await getPlatformServiceSettings();setPlatformServices(rows||[]);if(!rows?.some(row=>row.service_key==='tour_packages'&&row.enabled===true)){Alert.alert(lang==='hi'?'पर्यटन सेवा शीघ्र शुरू होगी':'Travel service coming soon',lang==='hi'?'Tour और Destination सेवा Devbhoomi Safar पर शीघ्र शुरू होगी।':'Tours and destinations will be available soon on Devbhoomi Safar.');return;}setRole('customer');loadTours();}catch(e){Alert.alert(lang==='hi'?'सेवा उपलब्ध नहीं':'Service unavailable',e?.message||'Could not load tour packages.');}}} style={{flex:1,backgroundColor:'#FFFFFF',borderRadius:16,padding:13,borderWidth:1,borderColor:'#DCE8F0',elevation:2}}><Text style={{fontSize:26}}>🏔️</Text><Text style={{color:DARK,fontSize:13,fontWeight:'900',marginTop:7}}>{lang==='hi'?'टूर पैकेज':'Tour Packages'}</Text><Text style={{color:'#61748A',fontSize:10,marginTop:3}}>{lang==='hi'?'चारधाम और उत्तराखंड यात्राएँ':'Char Dham and Uttarakhand trips'}</Text></TouchableOpacity>
              <TouchableOpacity activeOpacity={0.88} onPress={async()=>{try{const rows=await getPlatformServiceSettings();setPlatformServices(rows||[]);if(!rows?.some(row=>row.service_key==='tour_packages'&&row.enabled===true)){Alert.alert(lang==='hi'?'पर्यटन सेवा शीघ्र शुरू होगी':'Travel service coming soon',lang==='hi'?'पर्यटन स्थल Devbhoomi Safar पर शीघ्र शुरू होंगे।':'Destinations will be available soon on Devbhoomi Safar.');return;}setRole('customer');loadTourismDestinations();}catch(e){Alert.alert(lang==='hi'?'सेवा उपलब्ध नहीं':'Service unavailable',e?.message||'Could not load destinations.');}}} style={{flex:1,backgroundColor:'#FFFFFF',borderRadius:16,padding:13,borderWidth:1,borderColor:'#DCE8F0',elevation:2}}><Text style={{fontSize:26}}>📍</Text><Text style={{color:DARK,fontSize:13,fontWeight:'900',marginTop:7}}>{lang==='hi'?'पर्यटन स्थल':'Explore Destinations'}</Text><Text style={{color:'#61748A',fontSize:10,marginTop:3}}>{lang==='hi'?'गढ़वाल और कुमाऊँ खोजें':'Explore Garhwal and Kumaon'}</Text></TouchableOpacity>
            </View>
            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{lang === 'hi' ? 'लॉगिन और अपने पैनल में जाएँ' : 'Login and choose your panel'}</Text>
            <View style={[styles.infoBox,{borderWidth:1,borderColor:'#DCE8F0',borderRadius:18,marginTop:4,elevation:2}]}>
              <Text style={styles.cardTitle}>{sessionUser ? (sessionUser.phone ? `लॉगिन: ${sessionUser.phone}` : (lang === 'hi' ? 'आप लॉगिन हैं' : 'You are logged in')) : (lang === 'hi' ? 'मोबाइल OTP लॉगिन' : 'Mobile OTP Login')}</Text>
              {!sessionUser ? <>
                <Text style={styles.fieldLabel}>{lang==='hi'?'मोबाइल नंबर':'Mobile number'}</Text>
                <View style={{ flexDirection:'row', alignItems:'center', borderWidth:1, borderColor:'#D6DEE8', borderRadius:10, backgroundColor:'#FFFFFF', marginBottom:10, minHeight:50 }}>
                  <View style={{ paddingHorizontal:14, paddingVertical:13, borderRightWidth:1, borderRightColor:'#D6DEE8', backgroundColor:'#F3F6FA', borderTopLeftRadius:10, borderBottomLeftRadius:10 }}>
                    <Text style={{ color:'#172B4D', fontSize:16, fontWeight:'800' }}>🇮🇳 +91</Text>
                  </View>
                  <TextInput testID="dsafar-auth-phone" style={[styles.input, { flex:1, marginBottom:0, borderWidth:0, backgroundColor:'transparent' }]} placeholder={lang==='hi'?"जैसे: 98•••••••• (10 अंक)":"E.g. 98•••••••• (10 digits)"} keyboardType="number-pad" maxLength={10} value={authPhone} editable={!busy} onChangeText={changeLoginPhone} />
                </View>
                {otpSent && loginChallenge?.method==='missed_call' && <>
                  <Text style={styles.cardTitle}>{lang==='hi'?'पहली बार मोबाइल सत्यापन':'First-time mobile verification'}</Text>
                  <Text style={styles.cardSub}>{lang==='hi'?'अपने दर्ज किए हुए मोबाइल नंबर से नीचे दिए नंबर पर मिस्ड कॉल दें। फिर जाँचें।':'Give a missed call from your entered mobile number to the number below, then check.'}</Text>
                  <Text selectable style={{fontSize:22,fontWeight:'800',color:DARK,textAlign:'center',marginVertical:8}}>{loginChallenge.callNumber}</Text>
                  <Button title={lang==='hi'?'मिस्ड कॉल दें':'Give missed call'} disabled={busy} onPress={()=>{const n=loginChallenge.callNumber;if(/^\+?[0-9]{8,15}$/.test(n))Linking.openURL('tel:'+n).catch(()=>Alert.alert(lang==='hi'?'फोन नहीं खुला':'Could not open dialler'));}} />
                </>}
                {otpSent && loginChallenge?.method==='app_generated' && <>
                  <Text style={styles.cardSub}>{lang==='hi'?'आपके सत्यापित फोन के लिए नया OTP:':'New OTP for your verified device:'}</Text>
                  <Text selectable style={{fontSize:24,fontWeight:'800',color:DARK,textAlign:'center',letterSpacing:4,marginVertical:8}}>{loginChallenge.code}</Text>
                  <TextInput testID="dsafar-auth-otp" fieldTitle={lang==='hi'?'ऊपर दिखा OTP लिखें':'Enter OTP shown above'} style={styles.input} placeholder="••••••" keyboardType="number-pad" maxLength={6} value={authCode} onChangeText={v=>setAuthCode(String(v).replace(/\D/g,'').slice(0,6))} />
                </>}
                <Button title={otpSent ? (loginChallenge?.method==='missed_call'?(lang==='hi'?'मिस्ड कॉल सत्यापित करें':'Check missed call'):(lang==='hi'?'OTP सत्यापित करें':'Verify OTP')) : (lang==='hi'?'मोबाइल सत्यापित करें':'Verify mobile number')} onPress={otpSent ? confirmLoginOtp : ()=>sendLoginOtp()} disabled={busy} />
                {otpSent && <><Button title={lang==='hi'?'मोबाइल नंबर बदलें':'Change mobile number'} onPress={() => changeLoginPhone(authPhone)} disabled={busy} color="#777" />
                  <Button title={otpCooldown>0?(lang==='hi'?`नया सत्यापन (${otpCooldown}s)`:`New verification (${otpCooldown}s)`):(lang==='hi'?'नया सत्यापन शुरू करें':'Start new verification')} onPress={resendLoginOtp} disabled={otpCooldown>0||busy} color="#777" />
                </>}
              </> : <Button title="Logout" onPress={() => runBusy(async () => { const userId = sessionUser.id;
                await pushRegistration.revoke(userId, { suspend:true, preservePreference:true });
                try { await signOut(); setSessionUser(null); }
                catch (error) { pushRegistration.setActiveUser(userId); throw error; } })} color="#777" />}
              {!isSupabaseConfigured && <Text style={styles.cardSub}>Supabase URL/key configure करें।</Text>}
            </View>

            <Text style={styles.cardSub}>{lang === 'hi' ? 'नीचे दिए गए आइकन से अपना पैनल चुनें।' : 'Choose your panel using the icons below.'}</Text>
          </>
        ) : page === 'adminSecret' ? (
          <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Header title={lang === 'hi' ? 'सुरक्षित Admin प्रवेश' : 'Secure Admin Access'} />
            <Text style={styles.cardSub}>{lang === 'hi' ? 'अधिकृत Admin ईमेल और पासवर्ड से लॉगिन करें। इसके बाद Secret Code और Server Admin अनुमति जाँची जाएगी।' : 'Sign in with an authorized Admin email and password. The secret code and server-side Admin authorization will then be checked.'}</Text>
            <TextInput testID="dsafar-admin-email" fieldTitle={lang==='hi'?"Admin ईमेल":"Admin email"} value={adminTestEmail} onChangeText={setAdminTestEmail} autoCapitalize="none" keyboardType="email-address" placeholder={lang==='hi'?"जैसे: admin@example.com":"E.g. admin@example.com"} placeholderTextColor={FORM_HINT_COLOR} style={[styles.input, { marginTop:14, marginBottom:10 }]} />
            <TextInput testID="dsafar-admin-password" fieldTitle={lang==='hi'?"Admin पासवर्ड":"Admin password"} value={adminTestPassword} onChangeText={setAdminTestPassword} secureTextEntry autoCapitalize="none" placeholder={lang==='hi'?"अपना Admin पासवर्ड भरें":"Enter your Admin password"} placeholderTextColor={FORM_HINT_COLOR} style={[styles.input, { marginBottom:10 }]} />
            <TextInput testID="dsafar-admin-code" fieldTitle={lang==='hi'?"Admin Secret Code":"Admin secret code"} value={adminSecretCode} onChangeText={setAdminSecretCode} secureTextEntry autoCapitalize="none" maxLength={32} placeholder={lang==='hi'?"आपको दिया गया Secret Code":"Enter your assigned secret code"} placeholderTextColor={FORM_HINT_COLOR} style={[styles.input, { marginBottom:14 }]} />
            <Button title={lang === 'hi' ? 'Admin Login और सत्यापन' : 'Admin Login & Verify'} disabled={!adminTestEmail.trim() || !adminTestPassword || !adminSecretCode.trim() || busy} onPress={() => runBusy(async () => {
              const previousUserId = sessionUser?.id;
              if (previousUserId) await pushRegistration.revoke(previousUserId, { suspend:true, preservePreference:true });
              let signInData;
              try {
                const result = await supabase.auth.signInWithPassword({ email: adminTestEmail.trim(), password: adminTestPassword });
                if (result.error) throw result.error;
                signInData = result.data;
              } catch (error) {
                pushRegistration.setActiveUser(previousUserId);
                if (previousUserId) pushRegistration.refresh(previousUserId, { force:true }).then(status => setPushState({ userId:previousUserId, status })).catch(() => {});
                throw error;
              }
              pushRegistration.setActiveUser(signInData?.session?.user?.id);
              if (!signInData?.session?.user) throw new Error(lang === 'hi' ? 'Admin Login Session नहीं बना।' : 'Admin login session could not be created.');
              const result = await verifyAdminSecretEntry(adminSecretCode.trim());
              if (!result?.authorized) throw new Error(lang === 'hi' ? 'Secret Code या Admin अनुमति सही नहीं है।' : 'Secret code or Admin authorization is invalid.');
              const access = await loadMyAdminAccess();
              if (!access || access.active !== true || !['owner','operator'].includes(String(access.admin_level || '').toLowerCase())) throw new Error(lang === 'hi' ? 'इस खाते को Admin Panel की अनुमति नहीं है।' : 'This account is not authorized for the Admin Panel.');
              setAdminAccess(access); setAdminSecretCode(''); setAdminTestPassword(''); setRole('admin'); go('panel');
            })} />
            <Button title={lang === 'hi' ? 'वापस जाएँ' : 'Back'} color="#64748B" onPress={() => { setAdminSecretCode(''); setAdminTestPassword(''); setAdminTestEmail(''); go('home'); }} />
          </View>
        ) : page === 'declaration' ? (
          <View style={[styles.record, role === 'admin' && { borderWidth:1, borderColor:'#DCE7EF', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:16, elevation:2, shadowColor:ADMIN_DEEP, shadowOpacity:0.06, shadowRadius:4, shadowOffset:{width:0,height:2} }]}>
            <Header title={lang === 'hi' ? declarationDoc?.title_hi || 'स्व-घोषणा' : declarationDoc?.title_en || 'Self-Declaration'} />
            <Text style={styles.cardSub}>{declarationReadOnly ? (lang==='hi'?'स्वीकृत घोषणा-पत्र। इसे आप दोबारा पढ़ सकते हैं।':'Accepted declaration. You can read it again.') : (lang === 'hi' ? 'कृपया पूरी घोषणा ध्यान से पढ़ें। सहमति देने के बाद ही Registration Form खुलेगा।' : 'Please read the complete declaration carefully. The registration form will open only after acceptance.')}</Text>
            <View style={{ borderWidth:1, borderColor:'#ddd', borderRadius:10, padding:12, flexShrink:0 }}><Text style={{ color:'#222', lineHeight:24 }}>{lang === 'hi' ? declarationDoc?.body_hi : declarationDoc?.body_en}</Text></View>
            {declarationReadOnly ? <Button title={lang==='hi'?'पैनल पर लौटें':'Return to panel'} onPress={() => go(declarationReturnPage)} /> : <>
            <TouchableOpacity onPress={() => setDeclarationAccepted(v => !v)} style={{ flexDirection:'row', alignItems:'center', paddingVertical:16, gap:10 }}>
              <Text style={{ fontSize:24, color:declarationAccepted ? GREEN : '#555' }}>{declarationAccepted ? '☑' : '☐'}</Text>
              <Text style={[styles.cardSub, { flex:1 }]}>{lang === 'hi' ? 'मैंने ऊपर दी गई स्व-घोषणा पूरी पढ़ ली है और इसकी शर्तों को स्वीकार करता/करती हूँ।' : 'I have read the full self-declaration above and agree to its terms.'}</Text>
            </TouchableOpacity>
            <Button title={lang === 'hi' ? 'स्व-घोषणा स्वीकार करें और आगे बढ़ें' : 'Accept Declaration & Continue'} disabled={!declarationAccepted || busy} onPress={submit} />
            </>}
            <Text style={styles.cardSub}>{lang === 'hi' ? 'दस्तावेज़ संस्करण: ' : 'Document version: '}{declarationDoc?.version || '—'}</Text>
          </View>
        ) : isPanel ? (
          <>
            <Header title={label(panelTitle[role])} admin={role === 'admin'} />
            {premiumActive && role === 'driver' && driverProfile ? <View style={premiumLayout.panelSummary}><View style={premiumLayout.summaryRow}><MaterialCommunityIcons name="shield-check-outline" size={24} color={premium.sky}/><Text style={premiumLayout.summaryTitle}>{lang==='hi'?'ड्राइवर प्रोफाइल':'Driver profile'}</Text></View><Text style={premiumLayout.summaryText}>{lang==='hi'?'स्थिति: ':'Status: '}{driverProfile.verification_status || '—'}</Text><Text style={premiumLayout.summaryText}>{lang==='hi'?'वाहन: ':'Vehicles: '}{ownedVehicles.length}</Text></View> : null}
            {premiumActive && role === 'hotel' && ownedHotels.length ? <View style={premiumLayout.panelSummary}><View style={premiumLayout.summaryRow}><MaterialCommunityIcons name="office-building-outline" size={24} color={premium.sky}/><Text style={premiumLayout.summaryTitle}>{lang==='hi'?'मेरे होटल / होमस्टे':'My hotels / homestays'}</Text></View><Text style={premiumLayout.summaryText}>{lang==='hi'?'पंजीकृत होटल: ':'Registered properties: '}{ownedHotels.length}</Text></View> : null}
            {['driver','hotel','vehicle_owner'].includes(role) && sessionUser?.id ? <Button
              title={lang==='hi'?'घोषणा-पत्र फिर पढ़ें':'Read declaration again'}
              disabled={busy}
              onPress={() => runBusy(() => openPartnerDeclaration(role==='hotel'?'hotel_owner':role, 'panel', true))}
            /> : null}

            <Text style={[styles.sectionTitle, role === 'admin' && { backgroundColor:'#EAF5FB', borderLeftWidth:4, borderLeftColor:ADMIN_ORANGE, borderRadius:10, paddingHorizontal:12, paddingVertical:8, overflow:'hidden' }]}>{t.choose}</Text>
            <View style={premiumActive ? premiumLayout.panelGrid : undefined}>
            {(role === 'admin'
              ? menu[role].filter(adminMenuAllowed)
              : role === 'customer'
                ? menu[role].filter(k => { const enabled = key => platformServices.find(row => row.service_key === key)?.enabled === true; if (k === 'taxi') return enabled('local_taxi') || enabled('outstation_taxi') || enabled('sharing_taxi'); if (k === 'hotelService') return enabled('hotel'); if (k === 'tour' || k === 'tourismExplorer') return enabled('tour_packages'); if (k === 'parcel') return enabled('parcel'); return true; })
                : role === 'driver'
                  ? (driverProfile && ownedVehicles.length ? menu.driver.filter(k => (k!=='register' || (driverProfile.verification_status==='pending' && !driverRegistrationSubmitted(driverDocumentRows,ownedVehicles))) && k!=='addVehicle') : ['register'])
                  : role === 'hotel'
                    ? (ownedHotels.length ? menu.hotel.filter(k => k !== 'register' || ownedHotels.some(h=>h.approval_status==='pending')) : ['register'])
                    : menu[role]).map(k => (
              <React.Fragment key={k}>
              {role === 'admin' && ADMIN_MENU_GROUPS.find(group => group.keys.filter(adminMenuAllowed)[0] === k) ? (
                <View style={{ marginTop: 18, marginBottom: 9, paddingHorizontal: 4, paddingVertical: 9, borderBottomWidth: 2, borderBottomColor: ADMIN_ORANGE }}>
                  <Text style={{ color: ADMIN_DEEP, fontSize: 15, fontWeight: '900' }}>{ADMIN_MENU_GROUPS.find(group => group.keys.filter(adminMenuAllowed)[0] === k).title}</Text>
                </View>
              ) : null}
              <Card
                key={k}
                admin={role === 'admin'}
                tile={premiumActive}
                iconKey={k}
                title={role === 'hotel' && k === 'register' ? (lang === 'hi' ? 'होटल / होमस्टे रजिस्ट्रेशन' : 'Hotel / Homestay Registration') : k === 'notifications' && notificationUnreadCount > 0 ? `${label(k)} (${notificationUnreadCount})` : label(k)}
                icon={icons[k] || '📌'}
                onPress={() => {
                  if (k === 'tour') {
                    loadTours();
                  } else if (k === 'tourismExplorer') {
                    loadTourismDestinations();
                  } else if (k === 'adminMessages') {
                    if (adminMenuAllowed('adminMessages')) go('adminMessages');
                  } else if (k === 'supportInbox') {
                    openUnifiedSupport();
                  } else if (k === 'notifications') {
                    runBusy(async () => { const rows = await getMyNotifications(); setNotificationRows(rows || []); go('notifications'); });
                  } else if (role === 'admin' && k === 'reports' && adminMenuAllowed('reports')) {
                    runBusy(async () => {
                      const [rows, dispatchStats] = await Promise.all([
                        getAdminTaxiFinanceReport(),
                        getAdminLocalTaxiDispatchStats()
                      ]);
                      setRoleItems(rows || []);
                      setAdminLocalTaxiDispatchStats(dispatchStats || []);
                      go('reports');
                    });
                  } else if (role === 'admin' && ['dashboard','safety','documentExpiry','driverManagement','vehicleManagement','hotelManagement','sharingBookings','rules','serviceControls','approvals','driverDocumentReview','driverVehicleReview','seatLayouts','vehicleOwnerReview','hotelPhotoReview','hotelDocumentReview','fares','routeFares','bookings','complaints','users','ads','aiAds','adminUsers','serviceAreas','tourPackages','tourismDestinations','parcelBookings','auditLogs','subscriptionPayments','partnerSubscriptions','financialManagement','paymentGateway','settings'].includes(k)) {
                    loadAdminSection(k);
                  } else if (role === 'hotel' && k === 'bookings') {
                    runBusy(async () => { const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); go('hotelOwnerBookings'); });
                  } else if (role === 'hotel' && k === 'earnings') {
                    runBusy(async () => { const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); go('earnings'); });
                  } else if (k === 'supportChat' && role === 'admin') {
                    openHotelChat();
                  } else if (k === 'supportChat' && role === 'hotel') {
                    runBusy(async () => { const rows = await getMyHotels(); setOwnedHotels(rows || []); const threads = await getHotelSupportThreads(); setChatThreads(threads || []); go('supportChat'); });
                  } else if (role === 'hotel' && (k === 'rooms' || k === 'availability' || k === 'hotelLocation' || k === 'hotelPhotos' || k === 'hotelDocuments')) {
                    runBusy(async () => { const rows = await getMyHotels(); setOwnedHotels(rows || []); setSelectedHotelPhoto(null); if(['rooms','hotelPhotos'].includes(k) && rows?.length===1){setHotelPhotoRows(await getMyHotelImages(rows[0].id)||[]);go(k,k==='rooms'?roomDraft(rows[0].id):{hotel_id:rows[0].id,image_type:'gallery'});}else{setHotelPhotoRows([]);go(k);} });
                  } else if (role==='customer' && k==='parcelHandover') {
                    runBusy(async()=>{setParcelHandoverCodes({});setParcelHandoverRows(await listMyParcelHandoverCodes()||[]);go('parcelHandover');});
                  } else if (role === 'driver' && k === 'parcelRides') {
                    runBusy(async () => { const rows = await getMyTripParcels(); setDriverParcelRows(rows || []); go('parcelDriver'); });
                  } else if (role === 'driver' && k === 'subscription') {
                    runBusy(async () => { const data = await getDriverSubscriptionOverview(); setDriverSubscriptionData(data); go('subscription'); });
                  } else if (role === 'driver' && k === 'addVehicle') {
                    go('addVehicle'); setForm({ owner_is_self: true });
                  } else if (role === 'driver' && ['publishTrip','publishPersonalRoute','driverVehicles','documents','serviceAreasDriver'].includes(k)) {
                    runBusy(async () => {
                      const profile = await getMyDriverProfile();
                      setDriverProfile(profile || null);
                      if (!profile) {
                        Alert.alert('पहले Driver Registration करें', 'Vehicle या Documents जमा करने से पहले Driver Profile बनाना जरूरी है।');
                        go('register');
                        return;
                      }
                      const [rows, documents] = await Promise.all([
                        getMyVehicles(),
                        getMyDriverDocuments()
                      ]);
                      setOwnedVehicles(rows || []);
                      setDriverDocumentRows(documents || []);
                      if (k === 'documents') setRoleItems(documents || []);
                      if (k === 'publishPersonalRoute') setRoleItems(await getMyPersonalOutstationRoutes() || []);
                      if (k === 'serviceAreasDriver' || k === 'publishTrip' || k === 'publishPersonalRoute') {
                        const areas = await getDriverAvailableServiceAreas();
                        setDriverAreaRows(areas || []);
                        setSelectedDriverAreaIds(profile.service_areas?.length ? profile.service_areas : (profile.admin_service_areas || []));
                      }
                      if (['publishTrip','publishPersonalRoute'].includes(k) && (profile?.verification_status !== 'approved' || !(rows || []).some(v => v.active && v.verification_status === 'approved'))) {
                        Alert.alert('अभी Trip प्रकाशित नहीं हो सकती', 'Driver Profile और कम-से-कम एक Vehicle की Devbhoomi Safar से मंजूरी जरूरी है।');
                        go('driverVehicles');
                        return;
                      }
                      go(k);
                    });
                  } else if (role === 'driver' && k === 'rides') {
                    runBusy(async () => { const profile = await getMyDriverProfile(); setDriverOnline(Boolean(profile?.online)); const [shared,pending,advances,homeRequests] = await Promise.all([getMySharingTrips(),getMyPendingSharingRequests(),getMySharingHomePickupAdvances(),getMyPendingHomePickupRequests()]); setSharingDriverTrips(shared || []); setPendingSharingRequests(pending || []); setSharingHomePickupAdvances(advances || []); setPendingHomePickupRequests(homeRequests || []); if (profile?.online) { const [rows, active] = await Promise.all([getOpenTaxiBookings(), getMyActiveTaxiRides()]); setRoleItems(rows || []); setActiveDriverRides(active || []); } else { setRoleItems([]); setActiveDriverRides([]); } go('rides'); });
                  } else {
                    go(k);
                  }
                }}
              />
              </React.Fragment>
            ))}
            </View>
            {role === 'customer' && (
              <EmergencyButton lang={lang} active={localEmergency.active === 'customer'} onPress={startCustomerEmergency} />
            )}
          </>
        ) : (
          <>
            <Header title={label(page)} />
            {renderForm()}
          </>
        )}

        {!isHome && (
          <View style={{ flexDirection:'row', gap:10, marginTop:4, marginBottom:8 }}>
            <View style={{ flex:1 }}>
              <Button
                title={t.back}
                color={GREEN}
                onPress={() => {
                  if (page === 'panel') go('home');
                  else go('panel');
                }}
              />
            </View>
            <View style={{ flex:1 }}>
              <Button
                title={lang === 'hi' ? '⌂ होम पर जाएँ' : '⌂ Go to Home'}
                color="#173B8F"
                onPress={() => {
                  setAdminSecretCode('');
                  setAdminTestPassword('');
                  setAdminTestEmail('');
                  go('home');
                }}
              />
            </View>
          </View>
        )}
      </ScrollView>

      {isHome && (
        <View style={premiumLayout.bottomNav}>
          {[
            { key:'customer', icon:'👤', hi:'ग्राहक', en:'Customer' },
            { key:'driver', icon:'🚕', hi:'ड्राइवर', en:'Driver' },
            { key:'hotel', icon:'🏨', hi:'होटल मालिक', en:'Hotel Owner' },
          ].map(item => (
            <TouchableOpacity key={item.key} accessibilityRole="button" accessibilityLabel={lang === 'hi' ? item.hi : item.en} onPress={() => {
              if (item.key === 'driver' || item.key === 'hotel') {
                runBusy(() => openPartnerPanel(item.key));
              } else { setRole('customer'); go('panel'); }
            }} style={premiumLayout.navItem}>
              <MaterialCommunityIcons name={premiumIconNames[item.key]} size={25} color={premium.sky}/>
              <Text style={premiumLayout.navLabel}>{lang === 'hi' ? item.hi : item.en}</Text>
            </TouchableOpacity>
          ))}
        </View>
      )}
      <View style={styles.footer}>
        <Text style={styles.footerText}>DEVBOOMI SAFAR • Uttarakhand</Text>
      </View>
      </KeyboardAvoidingView>
    </SafeAreaView>
    </DriverFocusContext.Provider>
  );
}

const legacyStyles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: '#FFFFFF'
  },
  keyboardAvoiding: {
    flex: 1
  },
  topBar: {
    backgroundColor: DARK,
    paddingHorizontal: 16,
    paddingTop: Platform.OS === 'android' ? 8 : 13,
    paddingBottom: 8,
    minHeight: 68,
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center'
  },
  brandLockup: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    minHeight: 56,
    minWidth: 220,
    paddingHorizontal: 10,
    paddingVertical: 7
  },
  brandLogo: { width: 48, height: 48, borderRadius: 10 },
  brandSmall: {
    color: 'white',
    fontWeight: 'bold',
    fontSize: 18
  },
  languageRow: {
    alignItems: 'flex-end',
    marginTop: -7,
    marginBottom: 12
  },
  langButton: {
    backgroundColor: 'white',
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 20
  },
  langText: {
    color: DARK,
    fontWeight: 'bold'
  },
  scroll: {
    padding: 16,
    paddingBottom: 120
  },
  header: {
    backgroundColor: GREEN,
    borderRadius: 15,
    padding: 22,
    marginBottom: 18
  },
  headerTitle: {
    fontSize: 25,
    fontWeight: 'bold',
    color: 'white'
  },
  headerSub: {
    color: '#FFF4E8',
    fontSize: 14,
    marginTop: 7
  },
  welcome: {
    backgroundColor: '#F2F5FA',
    borderRadius: 14,
    padding: 18,
    marginBottom: 18
  },
  welcomeTitle: {
    fontSize: 21,
    color: DARK,
    fontWeight: 'bold'
  },
  welcomeSub: {
    color: '#34445F',
    marginTop: 6
  },
  sectionTitle: {
    fontSize: 19,
    fontWeight: 'bold',
    color: DARK,
    marginTop: 8,
    marginBottom: 12
  },
  card: {
    backgroundColor: 'white',
    borderRadius: 13,
    padding: 16,
    marginBottom: 11,
    flexDirection: 'row',
    alignItems: 'center',
    elevation: 2,
    borderWidth: 1,
    borderColor: '#DCE7EF'
  },
  cardIcon: {
    fontSize: 27,
    marginRight: 14
  },
  cardImage: {
    width: 76, height: 76, borderRadius: 10, marginRight: 14, backgroundColor: '#EAF0F5'
  },
  cardTitle: {
    color: '#111318',
    fontSize: 16,
    fontWeight: 'bold'
  },
  cardSub: {
    color: '#5D7180',
    fontSize: 12,
    marginTop: 5
  },
  arrow: {
    fontSize: 27,
    color: GREEN,
    marginLeft: 8
  },
  button: {
    width: '100%',
    borderRadius: 12,
    padding: 15,
    alignItems: 'center',
    marginTop: 14,
    marginBottom: 15
  },
  buttonText: {
    color: 'white',
    fontSize: 16,
    fontWeight: 'bold'
  },
  fieldWrap: { marginBottom: 13 },
  fieldHint: {marginTop:5,fontSize:12,lineHeight:17,color:FORM_HINT_COLOR},
  locationSuggestions: { backgroundColor:'#FFFFFF', borderWidth:1, borderColor:'#CBDCE8', borderRadius:10, marginTop:4, overflow:'hidden' },
  locationSuggestion: { padding:12, borderBottomWidth:1, borderBottomColor:'#DCE7EF' },
  fieldLabel: {
    fontSize: 14,
    color: DARK,
    fontWeight: 'bold',
    marginBottom: 6
  },
  input: {
    backgroundColor: 'white',
    borderWidth: 1,
    borderColor: '#CBDCE8',
    borderRadius: 10,
    paddingHorizontal: 13,
    paddingVertical: 12,
    fontSize: 15,
    color: '#111318'
  },
  infoBox: {
    padding: 20,
    backgroundColor: 'white',
    borderRadius: 12,
    marginVertical: 15
  },
  infoText: {
    color: '#34445F',
    fontSize: 15,
    textAlign: 'center'
  },
  empty: {
    padding: 18,
    color: '#5D7180',
    textAlign: 'center'
  },
  chatBox: { backgroundColor: '#F3F7FA', borderRadius: 12, padding: 10, marginVertical: 8 },
  chatBubble: { maxWidth: '88%', backgroundColor: '#FFFFFF', borderRadius: 12, padding: 10, marginVertical: 5, borderWidth: 1, borderColor: '#DCE7EF' },
  record: {
    backgroundColor: 'white',
    borderRadius: 12,
    padding: 14,
    marginBottom: 10
  },
  footer: {
    backgroundColor: DARK,
    padding: 10,
    alignItems: 'center'
  },
  footerText: {
    color: 'white',
    fontSize: 12
  }
});

const premiumHeroImage = require('./assets/premium-uttarakhand.jpg');
const premiumTravelStyles = createPremiumTravelStyles(legacyStyles);
