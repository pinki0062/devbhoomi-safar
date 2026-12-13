
import React, { useState, useEffect } from 'react';
import * as ImagePicker from 'expo-image-picker';
import * as DocumentPicker from 'expo-document-picker';
import {
  View, Text, TextInput, ScrollView, TouchableOpacity, Image,
  StyleSheet, SafeAreaView, StatusBar, Alert, Linking
} from 'react-native';
import { supabase, isSupabaseConfigured } from './src/services/supabase';
import {
  requestOtp, verifyOtp, signOut, upsertMyProfile,
  createTaxiBooking, listApprovedTourPackages, createTourBooking,
  createParcelBooking, createComplaint, getMyTaxiBookings,
  getMyHotelBookings, getMyTourBookings, getMyParcelBookings,
  getAvailableHotels, getAvailableSharedTrips, createHotelBooking,
  cancelHotelBooking, createSharedTaxiTrip, bookSharingSeats,
  cancelSharingBooking, registerMyDriverProfile, addMyVehicle, getMyVehicles,
  getMyDriverProfile, registerMyHotel, addHotelRoom, getMyHotels,
  getMyHotelOwnerBookings, confirmHotelOwnerBooking, rejectHotelOwnerBooking,
  getAdminPendingDrivers, getAdminPendingHotels, setAdminDriverStatus,
  setAdminHotelStatus, getAdminFareRules, getAdminBookings, getAdminComplaints, updateMyRoomInventory, getMyRoomInventory, createAdminFareRule, getAdminProfiles, uploadMyHotelImage, getMyHotelImages, getAdminPendingHotelImages, setAdminHotelImageStatus, getAdminPendingHotelDocuments, setAdminHotelDocumentStatus, uploadMyHotelDocument, getMyHotelDocuments, getHotelSupportThreads, getHotelSupportMessages, sendHotelSupportMessage, getHotelChatAttachmentUrl, getAdminDashboardSummary, getAdminAds, createAdminAd, setAdminAdStatus, getAdminOperatorAccounts, saveAdminOperator, setAdminOperatorActive
} from './src/services/backend';

const GREEN = '#087A45';
const DARK = '#075B35';

const words = {
  hi: {
    title: 'देवभूमि सफर',
    tagline: 'उत्तराखंड की यात्रा, अब आसान',
    choose: 'अपना पैनल चुनें',
    customer: 'ग्राहक पैनल',
    driver: 'ड्राइवर पैनल',
    hotel: 'होटल मालिक पैनल',
    hotelPhotos: 'होटल की फोटो', hotelDocuments: 'होटल के दस्तावेज़',
    admin: 'एडमिन पैनल',
    taxi: 'टैक्सी बुकिंग',
    local: 'लोकल टैक्सी',
    outstation: 'आउटस्टेशन टैक्सी',
    personal: 'पर्सनल टैक्सी',
    sharing: 'शेयरिंग टैक्सी',
    hotelService: 'होटल और होमस्टे',
    tour: 'टूर पैकेज',
    parcel: 'पार्सल सेवा',
    history: 'बुकिंग हिस्ट्री',
    support: 'सहायता और शिकायत',
    profile: 'मेरी प्रोफाइल',
    register: 'रजिस्ट्रेशन',
    addVehicle: 'अपना वाहन जोड़ें',
    publishTrip: 'शेयरिंग ट्रिप डालें',
    rides: 'राइड रिक्वेस्ट',
    earnings: 'कमाई और भुगतान',
    documents: 'डॉक्यूमेंट',
    rooms: 'कमरे और किराया',
    availability: 'कमरे की उपलब्धता',
    bookings: 'बुकिंग प्रबंधन',
    dashboard: 'एडमिन डैशबोर्ड',
    approvals: 'ड्राइवर और होटल अप्रूवल',
    hotelPhotoReview: 'होटल फोटो मंजूरी', hotelDocumentReview: 'होटल दस्तावेज़ जाँच',
    fares: 'किराया प्रबंधन',
    users: 'यूजर प्रबंधन',
    ads: 'विज्ञापन प्रबंधन', title: 'विज्ञापन शीर्षक', advertiser_type: 'विज्ञापनदाता प्रकार', image_path: 'इमेज स्टोरेज पाथ', start_at: 'शुरू होने की तारीख/समय', end_at: 'समाप्ति की तारीख/समय',
    reports: 'रिपोर्ट और कमाई', complaints: 'शिकायतें',
    settings: 'सेटिंग',
    name: 'पूरा नाम',
    mobile: 'मोबाइल नंबर',
    pickup: 'पिकअप स्थान',
    drop: 'ड्रॉप स्थान',
    stop1: 'Stop 1 (वैकल्पिक)',
    stop2: 'Stop 2 (वैकल्पिक)',
    date: 'यात्रा की तारीख',
    time: 'यात्रा का समय',
    vehicle: 'वाहन का प्रकार',
    message: 'अपनी जानकारी लिखें',
    submit: 'सबमिट करें',
    back: '← वापस जाएँ',
    language: 'English',
    welcome: 'आपका स्वागत है',
    save: 'सेव करें',
    status: 'बुकिंग स्थिति',
    price: 'किराया',
    address: 'होटल का पता', vehicle: 'वाहन श्रेणी', registration_number: 'वाहन नंबर', seats: 'सीटों की संख्या', room_type: 'कमरे का प्रकार', total_inventory: 'कुल कमरे', price_per_night: 'प्रति रात किराया', hotel_id: 'होटल ID',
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
    hotelPhotos: 'Hotel Photos', hotelDocuments: 'Hotel Documents',
    admin: 'Admin Panel',
    taxi: 'Taxi Booking',
    local: 'Local Taxi',
    outstation: 'Outstation Taxi',
    personal: 'Personal Taxi',
    sharing: 'Sharing Taxi',
    hotelService: 'Hotel & Homestay',
    tour: 'Tour Packages',
    parcel: 'Parcel Service',
    history: 'Booking History',
    support: 'Help & Complaints',
    profile: 'My Profile',
    register: 'Registration',
    addVehicle: 'Add Vehicle',
    publishTrip: 'Publish Sharing Trip',
    rides: 'Ride Requests',
    earnings: 'Earnings & Payments',
    documents: 'Documents',
    rooms: 'Rooms & Rates',
    availability: 'Room Availability',
    bookings: 'Manage Bookings',
    dashboard: 'Admin Dashboard',
    approvals: 'Driver & Hotel Approvals',
    hotelPhotoReview: 'Hotel Photo Review', hotelDocumentReview: 'Hotel Document Review',
    fares: 'Fare Management',
    users: 'User Management',
    ads: 'Advertisement Management', title: 'Advertisement Title', advertiser_type: 'Advertiser Type', image_path: 'Image Storage Path', start_at: 'Start Date/Time', end_at: 'End Date/Time',
    reports: 'Reports & Revenue', complaints: 'Complaints',
    settings: 'Settings',
    name: 'Full Name',
    mobile: 'Mobile Number',
    pickup: 'Pickup Location',
    drop: 'Drop Location',
    stop1: 'Stop 1 (Optional)',
    stop2: 'Stop 2 (Optional)',
    date: 'Travel Date',
    time: 'Travel Time',
    vehicle: 'Vehicle Type',
    message: 'Enter your details',
    submit: 'Submit',
    back: '← Go Back',
    language: 'हिंदी',
    welcome: 'Welcome',
    save: 'Save',
    status: 'Booking Status',
    price: 'Fare',
    address: 'Hotel Address', vehicle: 'Vehicle Category', registration_number: 'Vehicle Registration', seats: 'Number of Seats', room_type: 'Room Type', total_inventory: 'Total Rooms', price_per_night: 'Price per Night', hotel_id: 'Hotel ID',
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

const menu = {
  customer: ['taxi', 'hotelService', 'tour', 'parcel', 'history', 'support', 'profile'],
  driver: ['register', 'addVehicle', 'publishTrip', 'documents', 'rides', 'earnings', 'support'],
  hotel: ['register', 'hotelPhotos', 'hotelDocuments', 'rooms', 'availability', 'bookings', 'earnings', 'supportChat'],
  admin: ['dashboard', 'approvals', 'hotelPhotoReview', 'hotelDocumentReview', 'supportChat', 'fares', 'users', 'bookings', 'complaints', 'ads', 'reports', 'adminUsers', 'settings']
};

const icons = {
  taxi: '🚕', local: '🚖', outstation: '🚙',
  hotelService: '🏨', tour: '🏔️', parcel: '📦',
  history: '📋', support: '☎️', profile: '👤',
  register: '📝', documents: '📄', rides: '🚘',
  earnings: '💰', rooms: '🛏️', availability: '📅',
  bookings: '📖', hotelPhotos: '🖼️', hotelDocuments: '📄', approvals: '✅', hotelPhotoReview: '🖼️', hotelDocumentReview: '📄', fares: '💵',
  dashboard: '📊', users: '👥', ads: '📢', reports: '📈',
  settings: '⚙️', personal: '🚗', sharing: '🚐', supportChat: '💬', adminUsers: '🧑‍💼'
};

export default function App() {
  const [lang, setLang] = useState('hi');
  const [page, setPage] = useState('home');
  const [role, setRole] = useState('customer');
  const [form, setForm] = useState({});
  const [records, setRecords] = useState([]);
  const [sessionUser, setSessionUser] = useState(null);
  const [otpSent, setOtpSent] = useState(false);
  const [busy, setBusy] = useState(false);
  const [tourPackages, setTourPackages] = useState([]);
  const [remoteItems, setRemoteItems] = useState([]);
  const [authPhone, setAuthPhone] = useState('');
  const [authCode, setAuthCode] = useState('');
  const [ownedVehicles, setOwnedVehicles] = useState([]);
  const [ownedHotels, setOwnedHotels] = useState([]);
  const [roleItems, setRoleItems] = useState([]);
  const [hotelPhotoRows, setHotelPhotoRows] = useState([]);
  const [selectedHotelPhoto, setSelectedHotelPhoto] = useState(null);
  const [hotelDocumentRows, setHotelDocumentRows] = useState([]);
  const [selectedHotelDocument, setSelectedHotelDocument] = useState(null);
  const [documentType, setDocumentType] = useState('Hotel Registration / होटल पंजीकरण');
  const [chatThreads, setChatThreads] = useState([]);
  const [chatMessages, setChatMessages] = useState([]);
  const [chatThreadId, setChatThreadId] = useState(null);
  const [chatText, setChatText] = useState('');
  const [chatAttachment, setChatAttachment] = useState(null);
  const [roomInventoryRows, setRoomInventoryRows] = useState([]);
  const [hotelRoomCart, setHotelRoomCart] = useState([]);
  const [adminSummary, setAdminSummary] = useState(null);
  const [operatorAccounts, setOperatorAccounts] = useState([]);
  const [operatorPermissions, setOperatorPermissions] = useState(['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints']);

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => setSessionUser(data.session?.user || null));
    const { data: listener } = supabase.auth.onAuthStateChange((_event, session) => {
      setSessionUser(session?.user || null);
    });
    return () => listener.subscription.unsubscribe();
  }, []);

  const showError = (error) => Alert.alert(
    lang === 'hi' ? 'समस्या' : 'Error',
    error?.message || String(error)
  );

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

  const sendLoginOtp = () => runBusy(async () => {
    if (!/^\\+[1-9]\\d{7,14}$/.test(authPhone.trim())) {
      throw new Error('मोबाइल नंबर country code के साथ लिखें, जैसे +919876543210');
    }
    await requestOtp(authPhone.trim());
    setOtpSent(true);
    Alert.alert('OTP भेजा गया', 'SMS में आया OTP दर्ज करें।');
  });

  const confirmLoginOtp = () => runBusy(async () => {
    if (!authCode.trim()) throw new Error('OTP दर्ज करें।');
    await verifyOtp(authPhone.trim(), authCode.trim());
    const { data } = await supabase.auth.getUser();
    if (data.user) await upsertMyProfile({ preferred_language: lang });
    setOtpSent(false);
    setAuthCode('');
    Alert.alert('लॉगिन सफल', 'आपका मोबाइल नंबर सत्यापित हो गया है।');
  });

  const loadTours = () => runBusy(async () => {
    const data = await listApprovedTourPackages();
    setTourPackages(data || []);
    go('tour');
  });

  const loadHistory = () => runBusy(async () => {
    const [taxi, hotels, tours, parcels] = await Promise.all([
      getMyTaxiBookings(), getMyHotelBookings(), getMyTourBookings(), getMyParcelBookings()
    ]);
    const merged = [
      ...(taxi || []).map(x => ({ ...x, _kind: 'Taxi' })),
      ...(hotels || []).map(x => ({ ...x, _kind: 'Hotel' })),
      ...(tours || []).map(x => ({ ...x, _kind: 'Tour' })),
      ...(parcels || []).map(x => ({ ...x, _kind: 'Parcel' }))
    ].sort((a,b) => new Date(b.created_at || 0) - new Date(a.created_at || 0));
    setRemoteItems(merged);
    go('history');
  });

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
          const [taxi, hotels, tours, parcels] = await Promise.all([
            getMyTaxiBookings(), getMyHotelBookings(), getMyTourBookings(), getMyParcelBookings()
          ]);
          const merged = [
            ...(taxi || []).map(x => ({ ...x, _kind: 'Taxi' })),
            ...(hotels || []).map(x => ({ ...x, _kind: 'Hotel' })),
            ...(tours || []).map(x => ({ ...x, _kind: 'Tour' })),
            ...(parcels || []).map(x => ({ ...x, _kind: 'Parcel' }))
          ].sort((a,b) => new Date(b.created_at || 0) - new Date(a.created_at || 0));
          setRemoteItems(merged);
          Alert.alert(lang === 'hi' ? 'अनुरोध पूरा' : 'Request completed', lang === 'hi' ? 'होटल बुकिंग रद्द करने का अनुरोध सर्वर ने स्वीकार किया। Refund की स्थिति payment provider और cancellation policy के अनुसार जाँचें।' : 'The server accepted the hotel cancellation request. Check refund status according to the payment provider and cancellation policy.');
        }) }
      ]
    );
  };

  const t = words[lang];

  const label = (key) => t[key] || key;

  const go = (next) => {
    setForm({});
    setPage(next);
  };

  const update = (key, value) => {
    setForm(old => ({ ...old, [key]: value }));
  };

  const submit = () => runBusy(async () => {
    if (!sessionUser) throw new Error('पहले मोबाइल OTP से लॉगिन करें।');
    let result = null;
    if (page === 'sharing') {
      const trips = await getAvailableSharedTrips();
      setRemoteItems(trips || []);
      go('sharingSearch');
      return;
    } else if (['local','personal','outstation'].includes(page)) {
      if (!form.pickup || !form.drop || !form.date || !form.time) throw new Error('Pickup, Drop, तारीख और समय भरें।');
      const scheduled = new Date(`${form.date}T${form.time}`);
      if (Number.isNaN(scheduled.getTime())) throw new Error('तारीख YYYY-MM-DD और समय HH:MM में भरें।');
      result = await createTaxiBooking({
        booking_type: page === 'local' ? 'local' : 'outstation_personal',
        vehicle_category: form.vehicle || null,
        pickup: form.pickup, drop_location: form.drop,
        stops: [form.stop1, form.stop2].filter(value => String(value || '').trim()).map(address => ({ address: String(address).trim() })),
        scheduled_at: scheduled.toISOString(), language: lang
      });
    } else if (page === 'profile') {
      await upsertMyProfile({ full_name: form.name, preferred_language: lang });
      Alert.alert('प्रोफाइल सेव', 'प्रोफाइल backend में सेव हो गई।');
      setForm({});
      return;
    } else if (page === 'parcel') {
      if (!form.pickup || !form.drop) throw new Error('पार्सल pickup और drop भरें।');
      result = await createParcelBooking({
        pickup: form.pickup, drop_location: form.drop,
        parcel_details: { description: form.message || '', contact_name: form.name || '', contact_phone: form.mobile || '' }
      });
    } else if (page === 'support') {
      result = await createComplaint({ subject: form.name || 'Customer support', description: form.message || 'Support request' });
    } else if (page === 'tourBooking') {
      if (!form.package_id) throw new Error('पहले टूर पैकेज चुनें।');
      if (!/^\\d{4}-\\d{2}-\\d{2}$/.test(form.date || '')) throw new Error('यात्रा तारीख YYYY-MM-DD में भरें।');
      result = await createTourBooking({
        packageId: form.package_id, travelDate: form.date,
        adults: Number(form.adults || 1), children: Number(form.children || 0),
        paymentMethod: 'pay_at_hotel'
      });
    } else if (page === 'hotelBooking') {
      if (!form.hotel_id || !form.room_id || !form.check_in || !form.check_out) throw new Error('होटल, कमरा और check-in/check-out तारीख जरूरी हैं।');
      const checkInDate = new Date(`${form.check_in}T00:00:00`);
      const checkOutDate = new Date(`${form.check_out}T00:00:00`);
      if (Number.isNaN(checkInDate.getTime()) || Number.isNaN(checkOutDate.getTime())) throw new Error('तारीख YYYY-MM-DD format में भरें।');
      if (checkOutDate <= checkInDate) throw new Error('Check-out तारीख, check-in के बाद होनी चाहिए।');
      const quantity = Number(form.quantity || 1);
      const guests = Number(form.guests || 1);
      if (!Number.isInteger(quantity) || quantity < 1 || quantity > 10) throw new Error('कमरों की संख्या 1 से 10 के बीच रखें।');
      if (!Number.isInteger(guests) || guests < 1 || guests > 30) throw new Error('मेहमानों की संख्या 1 से 30 के बीच रखें।');
      const items = hotelRoomCart.length ? hotelRoomCart.map(item => ({ ...item, guests: Number(item.guests || guests) })) : [{ room_id: form.room_id, room_type: form.room_type, quantity, guests }];
      if (items.some(item => !Number.isInteger(Number(item.quantity)) || Number(item.quantity) < 1 || Number(item.quantity) > 10)) throw new Error('हर कमरे की संख्या 1 से 10 के बीच रखें।');
      if (items.some(item => !item.room_id)) throw new Error('हर चुने हुए कमरे की जानकारी अधूरी है।');
      result = await createHotelBooking({
        hotelId: form.hotel_id, checkIn: form.check_in, checkOut: form.check_out,
        guests: Number(form.guests || 1), paymentMethod: form.payment_method || 'pay_at_hotel', items
      });
      setHotelRoomCart([]);
    } else if (page === 'register' && role === 'driver') {
      await upsertMyProfile({ full_name: form.name, preferred_language: lang });
      result = await registerMyDriverProfile({ serviceAreas: (form.message || '').split(',').map(x => x.trim()).filter(Boolean) });
      Alert.alert('ड्राइवर आवेदन जमा', 'आपका आवेदन pending है। Admin approval के बाद ही ride accept कर पाएँगे।');
    } else if (page === 'addVehicle' && role === 'driver') {
      if (!form.vehicle || !form.registration_number || !form.seats) throw new Error('Vehicle category, registration number और seats जरूरी हैं।');
      result = await addMyVehicle({ category: form.vehicle, make_model: form.message, registration_number: form.registration_number, seats: form.seats });
      Alert.alert('वाहन जोड़ा गया', 'वाहन रिकॉर्ड सेव हुआ। Admin approval/verification की जरूरत हो सकती है।');
    } else if (page === 'publishTrip' && role === 'driver') {
      const departure = new Date(form.departure_at);
      if (!form.vehicle_id || !form.pickup || !form.drop || !form.total_seats || !form.fare_per_seat || Number.isNaN(departure.getTime())) throw new Error('Vehicle, pickup, drop, departure time, seats और fare भरें।');
      if (departure.getTime() < Date.now() + 2 * 60 * 60 * 1000) throw new Error('Sharing trip कम से कम 2 घंटे बाद का रखें।');
      result = await createSharedTaxiTrip({
        vehicleId: form.vehicle_id, pickup: form.pickup, dropLocation: form.drop,
        departureAt: departure.toISOString(), totalSeats: Number(form.total_seats),
        farePerSeat: Number(form.fare_per_seat)
      });
      Alert.alert('ट्रिप प्रकाशित', 'Sharing trip request backend में भेज दी गई।');
    } else if (page === 'register' && role === 'hotel') {
      if (!form.name || !form.address) throw new Error('होटल का नाम और पता जरूरी है।');
      result = await registerMyHotel({ name: form.name, address: form.address, description: form.message });
      Alert.alert('होटल आवेदन जमा', 'होटल pending approval में भेजा गया है।');
      setOwnedHotels(old => [result, ...old]);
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
    } else if (page === 'fares' && role === 'admin') {
      result = await createAdminFareRule(form);
      Alert.alert('Fare rule सेव', 'नया fare rule जोड़ दिया गया।');
    } else if (page === 'ads' && role === 'admin') {
      if (!form.title || !form.advertiser_type || !form.start_at || !form.end_at) throw new Error('विज्ञापन शीर्षक, प्रकार और शुरू/समाप्ति तारीख जरूरी हैं।');
      const startAt = new Date(form.start_at); const endAt = new Date(form.end_at);
      if (Number.isNaN(startAt.getTime()) || Number.isNaN(endAt.getTime()) || endAt <= startAt) throw new Error('तारीख YYYY-MM-DD या ISO format में दें और समाप्ति तारीख शुरू होने के बाद रखें।');
      result = await createAdminAd({ ...form, start_at: startAt.toISOString(), end_at: endAt.toISOString() });
      Alert.alert('विज्ञापन भेजा गया', 'विज्ञापन inactive/pending बनाया गया है। मंजूरी के बाद ही दिखेगा।');
      const ads = await getAdminAds(); setRoleItems(ads || []); go('adsList');
      return result;
    } else if (page === 'rooms' && role === 'hotel') {
      if (!form.hotel_id || !form.room_type || !form.total_inventory || !form.price_per_night) throw new Error('होटल, room type, inventory और rate भरें।');
      result = await addHotelRoom({ hotelId: form.hotel_id, roomType: form.room_type, totalInventory: form.total_inventory, pricePerNight: form.price_per_night });
      Alert.alert('कमरा जोड़ा गया', 'Room record सेव हो गया।');
    } else {
      throw new Error('इस स्क्रीन का live backend connection अभी अगली integration में जोड़ा जाएगा।');
    }
    Alert.alert('बुकिंग अनुरोध भेजा गया', result?.distanceText ? `रूट दूरी ${result.distanceText} · अनुमानित समय ${result.durationText || '—'}। स्थिति Booking History में देखें।` : 'रिकॉर्ड backend में भेज दिया गया है। स्थिति Booking History में देखें।');
    setForm({});
    return result;
  });

  const loadAdminSection = (section) => runBusy(async () => {
    let rows = [];
    if (section === 'dashboard') {
      const summary = await getAdminDashboardSummary();
      setAdminSummary(summary);
      go('adminDashboard');
      return;
    } else if (section === 'approvals') {
      const [drivers, hotels] = await Promise.all([getAdminPendingDrivers(), getAdminPendingHotels()]);
      rows = [...(drivers || []).map(x => ({ ...x, _kind: 'driver', _id: x.user_id })),
              ...(hotels || []).map(x => ({ ...x, _kind: 'hotel', _id: x.id }))];
    } else if (section === 'hotelPhotoReview') {
      rows = await getAdminPendingHotelImages();
    } else if (section === 'hotelDocumentReview') {
      rows = await getAdminPendingHotelDocuments();
    } else if (section === 'fares') rows = await getAdminFareRules();
    else if (section === 'bookings') rows = await getAdminBookings();
    else if (section === 'complaints') rows = await getAdminComplaints();
    else if (section === 'users') rows = await getAdminProfiles();
    else if (section === 'ads') rows = await getAdminAds();
    else if (section === 'adminUsers') { rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); }
    setRoleItems(rows || []);
    const pageBySection = {
      approvals: 'approvalsList', hotelPhotoReview: 'hotelPhotoReviewList',
      hotelDocumentReview: 'hotelDocumentReviewList', fares: 'faresList',
      bookings: 'bookingsList', complaints: 'complaintsList', users: 'usersList', ads: 'adsList', adminUsers: 'adminUsersList'
    };
    go(pageBySection[section] || (section + 'List'));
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
    admin: 'admin'
  };

  const Button = ({ title, onPress, color = GREEN }) => (
    <TouchableOpacity
      style={[styles.button, { backgroundColor: color }]}
      onPress={onPress}
    >
      <Text style={styles.buttonText}>{busy ? 'कृपया प्रतीक्षा करें…' : title}</Text>
    </TouchableOpacity>
  );

  const renderField = (field, keyboardType = 'default') => (
    <View key={field} style={styles.fieldWrap}>
      <Text style={styles.fieldLabel}>{label(field)}</Text>
      <TextInput
        style={styles.input}
        placeholder={label(field)}
        placeholderTextColor="#888"
        value={form[field] || ''}
        keyboardType={keyboardType}
        onChangeText={(v) => update(field, v)}
      />
    </View>
  );

  const Card = ({ title, subtitle, onPress, icon, imageUri }) => (
    <TouchableOpacity style={styles.card} onPress={onPress}>
      {imageUri ? <Image source={{ uri: imageUri }} style={styles.cardImage} /> : <Text style={styles.cardIcon}>{icon || '📌'}</Text>}
      <View style={{ flex: 1 }}>
        <Text style={styles.cardTitle}>{title}</Text>
        {!!subtitle && <Text style={styles.cardSub}>{subtitle}</Text>}
      </View>
      <Text style={styles.arrow}>›</Text>
    </TouchableOpacity>
  );

  const Header = ({ title }) => (
    <View style={styles.header}>
      <Text style={styles.headerTitle}>{title}</Text>
      <Text style={styles.headerSub}>{t.tagline}</Text>
    </View>
  );

  const renderForm = () => {
    let fields = [];
    if (page === 'adminDashboard') {
      const tiles = [
        ['Pending Drivers', adminSummary?.pendingDrivers ?? '—', 'approvals'],
        ['Pending Hotels', adminSummary?.pendingHotels ?? '—', 'approvals'],
        ['Pending Hotel Photos', adminSummary?.pendingHotelPhotos ?? '—', 'hotelPhotoReview'],
        ['Pending Hotel Documents', adminSummary?.pendingHotelDocuments ?? '—', 'hotelDocumentReview'],
        ['Recent Bookings', adminSummary?.recentBookings ?? '—', 'bookings'],
        ['Open Complaints', adminSummary?.openComplaints ?? '—', 'complaints'],
        ['Recent Users', adminSummary?.recentUsers ?? '—', 'users']
      ];
      return <><Text style={styles.sectionTitle}>प्रशासन की वर्तमान स्थिति</Text>
        {tiles.map(([title, value, section]) => <Card key={title} title={`${title} · ${value}`} subtitle="सूची खोलने के लिए चुनें" icon="📋" onPress={() => loadAdminSection(section)} />)}
        <Text style={styles.cardSub}>ये गिनतियाँ मौजूदा backend सूचियों पर आधारित हैं; ये वित्तीय ledger या lifetime totals नहीं हैं।</Text>
        <Button title="Refresh Dashboard" onPress={() => loadAdminSection('dashboard')} />
      </>;
    }
    if (page === 'adminUsersList') {
      const options = ['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints','advertisements','fare_management','reports'];
      return <><Text style={styles.sectionTitle}>Owner द्वारा Operator account जोड़ें</Text>
        <Text style={styles.cardSub}>पहले उस व्यक्ति का मोबाइल OTP से account बनना चाहिए। फिर उसका Supabase Auth User ID यहाँ डालें।</Text>
        {renderField('operator_user_id')}
        <Text style={styles.sectionTitle}>Operator permissions</Text>
        {options.map(key => <TouchableOpacity key={key} style={styles.card} onPress={() => setOperatorPermissions(old => old.includes(key) ? old.filter(x => x !== key) : [...old, key])}>
          <Text style={styles.cardTitle}>{operatorPermissions.includes(key) ? '☑' : '□'}  {key}</Text>
        </TouchableOpacity>)}
        <Button title="Operator सेव करें" onPress={() => runBusy(async () => { await saveAdminOperator({ userId: form.operator_user_id, permissions: operatorPermissions, active: true }); const rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); setForm({}); Alert.alert('सफल', 'Operator account सेव हो गया।'); })} />
        <Text style={styles.sectionTitle}>मौजूदा Admin / Operator</Text>
        {operatorAccounts.map(a => <View key={a.user_id} style={styles.record}>
          <Text style={styles.cardTitle}>{a.admin_level} · {a.user_id}</Text>
          <Text style={styles.cardSub}>स्थिति: {a.active ? 'Active' : 'Inactive'} · अधिकार: {(a.permission_set || []).join(', ') || 'कोई नहीं'}</Text>
          {String(a.admin_level).toLowerCase() === 'operator' ? <Button title={a.active ? 'Deactivate Operator' : 'Activate Operator'} color={a.active ? '#B3261E' : GREEN} onPress={() => runBusy(async () => { await setAdminOperatorActive(a.user_id, !a.active); const rows = await getAdminOperatorAccounts(); setOperatorAccounts(rows || []); })} /> : null}
        </View>)}
        <Text style={styles.cardSub}>महत्वपूर्ण: यह account management RPC Owner-only है। पुराने Admin action RPCs पर permission-wise server enforcement अगली security migration में आवश्यक है; तब तक Operator permissions को production security control न मानें।</Text>
      </>;
    }
    if (page === 'adsList') {
      return <><Button title="+ नया विज्ञापन बनाएँ" onPress={() => go('ads')} />
        {roleItems.length === 0 ? <Text style={styles.empty}>अभी कोई विज्ञापन रिकॉर्ड नहीं है।</Text> : roleItems.map(ad => <View key={ad.id} style={styles.record}>
          <Text style={styles.cardTitle}>{ad.title || 'Untitled ad'}</Text>
          <Text style={styles.cardSub}>प्रकार: {ad.advertiser_type || '—'} · स्थिति: {ad.approval_status || '—'} · {ad.active ? 'Active' : 'Inactive'}</Text>
          <Text style={styles.cardSub}>{ad.message || ''}</Text>
          <Text style={styles.cardSub}>{ad.start_at || ''} → {ad.end_at || ''}</Text>
          {ad.image_path ? <Text style={styles.cardSub}>Image path: {ad.image_path}</Text> : null}
          {ad.approval_status !== 'approved' ? <Button title="Approve & Activate" onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'approved'); const rows = await getAdminAds(); setRoleItems(rows || []); })} /> : <Button title="Pause Advertisement" color="#B3261E" onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'paused'); const rows = await getAdminAds(); setRoleItems(rows || []); })} />}
          {ad.approval_status !== 'rejected' ? <Button title="Reject" color="#777" onPress={() => runBusy(async () => { await setAdminAdStatus(ad.id, 'rejected'); const rows = await getAdminAds(); setRoleItems(rows || []); })} /> : null}
        </View>)}</>;
    }
    if (page === 'approvalsList') {
      return <>{roleItems.map(item => <View key={`${item._kind}-${item._id}`} style={styles.record}>
        <Text style={styles.cardTitle}>{item._kind === 'driver' ? 'Driver' : 'Hotel'} · {item.name || item.user_id || item.id}</Text>
        <Text style={styles.cardSub}>{item.address || item.verification_status || item.approval_status || ''}</Text>
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <Button title="Approve" onPress={() => runBusy(async () => {
            if (item._kind === 'driver') await setAdminDriverStatus(item._id, 'approved');
            else await setAdminHotelStatus(item._id, 'approved');
            setRoleItems(old => old.filter(x => x._id !== item._id));
            Alert.alert('Updated', 'Approval status update request sent.');
          })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => {
            if (item._kind === 'driver') await setAdminDriverStatus(item._id, 'rejected');
            else await setAdminHotelStatus(item._id, 'rejected');
            setRoleItems(old => old.filter(x => x._id !== item._id));
          })} />
        </View>
      </View>)}</>;
    }
    if (page === 'hotelPhotoReviewList' || page === 'hotelDocumentReviewList') {
      const isPhoto = page === 'hotelPhotoReviewList';
      return <>{roleItems.length === 0 ? <Text style={styles.empty}>अभी कोई Pending {isPhoto ? 'फोटो' : 'दस्तावेज़'} नहीं है।</Text> : roleItems.map(item => <View key={item.id} style={styles.record}>
        <Text style={styles.cardTitle}>{item.hotel_id} · {item.document_type || item.image_type || 'Hotel media'}</Text>
        {isPhoto && item.preview_url ? <Image source={{ uri: item.preview_url }} style={{ width: '100%', height: 180, borderRadius: 10 }} resizeMode="cover" /> : null}
        <Text style={styles.cardSub}>Owner: {item.owner_id} · Pending</Text>
        {!isPhoto && item.preview_url ? <Button title="दस्तावेज़ खोलें" onPress={() => Linking.openURL(item.preview_url).catch(() => Alert.alert('लिंक नहीं खुला', 'दस्तावेज़ URL उपलब्ध नहीं है।'))} /> : null}
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <Button title="Approve" onPress={() => runBusy(async () => { if (isPhoto) await setAdminHotelImageStatus(item.id, 'approved'); else await setAdminHotelDocumentStatus(item.id, 'approved'); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { if (isPhoto) await setAdminHotelImageStatus(item.id, 'rejected'); else await setAdminHotelDocumentStatus(item.id, 'rejected'); setRoleItems(old => old.filter(x => x.id !== item.id)); })} />
        </View>
      </View>)}</>;
    }
    if (page === 'faresList' || page === 'bookingsList' || page === 'reportsList' || page === 'complaintsList' || page === 'usersList' || page === 'hotelOwnerBookings') {
      return <>{page === 'faresList' && <Button title="नया Fare Rule जोड़ें" onPress={() => go('fares')} />}
      {roleItems.map((item, i) => <View key={item.id || item.group_id || i} style={styles.record}>
        <Text style={styles.cardTitle}>{item.title || item.subject || item.full_name || item.booking_type || item.booking_status || item.status || item.vehicle_category || 'Record'}</Text>
        <Text style={styles.cardSub}>{item.pickup ? `${item.pickup} → ${item.drop_location || ''}` : item.description || item.phone || item.hotel_id || item.area_type || item.id}</Text>
        <Text style={styles.cardSub}>{item.created_at || item.scheduled_at || ''}</Text>
        {page === 'hotelOwnerBookings' && (item.booking_status === 'pending' || item.booking_status === 'confirmed') ? <View style={{ flexDirection: 'row', gap: 8 }}>
          <Button title="Confirm" onPress={() => runBusy(async () => { await confirmHotelOwnerBooking(item.id); const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); })} />
          <Button title="Reject" color="#B3261E" onPress={() => runBusy(async () => { await rejectHotelOwnerBooking(item.id); const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); })} />
        </View> : null}
      </View>)}</>;
    }
    if (page === 'driverVehicles') {
      return <>{ownedVehicles.map(v => <View key={v.id} style={styles.record}>
        <Text style={styles.cardTitle}>{v.category} · {v.registration_number}</Text>
        <Text style={styles.cardSub}>{v.make_model || ''} · {v.seats} seats · {v.active ? 'Active' : 'Inactive'}</Text>
      </View>)}
      <Button title="Add vehicle" onPress={() => go('addVehicle')} /></>;
    }

    if (page === 'local' || page === 'personal' || page === 'sharing') {
      fields = page === 'personal'
        ? ['name', 'mobile', 'pickup', 'drop', 'stop1', 'stop2', 'date', 'time', 'vehicle']
        : ['name', 'mobile', 'pickup', 'drop', 'date', 'time', 'vehicle'];
    } else if (page === 'outstation') {
      fields = ['name', 'mobile', 'pickup', 'drop', 'stop1', 'stop2', 'date', 'time'];
    } else if (page === 'taxi') {
      return (
        <>
          <Card title={label('local')} icon="🚖" onPress={() => go('local')} />
          <Card title={label('outstation')} icon="🚙" onPress={() => go('outstation')} />
          <Card title={label('personal')} icon="🚗" onPress={() => go('personal')} />
          <Card title={label('sharing')} subtitle={lang === 'hi' ? 'कम से कम 2 घंटे पहले बुकिंग' : 'Book at least 2 hours in advance'} icon="🚐" onPress={() => go('sharing')} />
        </>
      );
    } else if (page === 'tour') {
      return (
        <>
          <Button title={lang === 'hi' ? 'ऑनलाइन पैकेज लोड करें' : 'Load live packages'} onPress={loadTours} />
          {tourPackages.length ? tourPackages.map(p => (
            <Card key={p.id} title={p.title} subtitle={`₹${p.adult_price ?? p.price ?? '—'} / वयस्क · ${p.duration_days || '—'} दिन`} icon="🏔️" onPress={() => {
              go('tourBooking');
              setForm({ package_id: p.id, message: p.title, adults: '1', children: '0' });
            }} />
          )) : <Text style={styles.empty}>पहले ऊपर से approved tour packages लोड करें।</Text>}
        </>
      );
    } else if (page === 'tourBooking') {
      fields = ['date', 'adults', 'children'];
    } else if (page === 'parcel') {
      fields = ['name', 'mobile', 'pickup', 'drop', 'date', 'message'];
    } else if (page === 'register' && role === 'driver') {
      fields = ['name', 'message'];
    } else if (page === 'register' && role === 'hotel') {
      fields = ['name', 'address', 'message'];
    } else if (page === 'addVehicle') {
      fields = ['vehicle', 'registration_number', 'seats', 'message'];
    } else if (page === 'publishTrip') {
      fields = ['vehicle_id', 'pickup', 'drop', 'departure_at', 'total_seats', 'fare_per_seat'];
    } else if (page === 'rooms') {
      fields = ['hotel_id', 'room_type', 'total_inventory', 'price_per_night'];
    } else if (page === 'availability' && role === 'hotel') {
      fields = ['room_id', 'date', 'available_count', 'price_override'];
    } else if (page === 'availability') {
      fields = ['date', 'message'];
    } else if (page === 'profile') {
      fields = ['name'];
    } else if (page === 'support') {
      fields = ['name', 'mobile', 'message'];
    } else if (page === 'fares' && role === 'admin') {
      fields = ['area_type', 'vehicle_category', 'base_fare', 'per_km', 'waiting_rate', 'night_rate', 'active_from'];
    } else if (page === 'fares') {
      fields = ['vehicle', 'price', 'message'];
    } else if (page === 'ads') {
      fields = ['title', 'advertiser_type', 'image_path', 'message', 'start_at', 'end_at'];
    } else if (page === 'settings') {
      fields = ['name', 'mobile', 'message'];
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
          <Text style={styles.sectionTitle}>अपनी बातचीत खोलें</Text>
          {chatThreads.map(th => <Card key={th.id} title={th.hotels?.name || `Hotel ${th.hotel_id}`} subtitle={`${th.status || 'open'} · पुरानी बातचीत`} icon="💬" onPress={() => runBusy(() => openThread(th))} />)}
          <Text style={styles.sectionTitle}>नई सहायता बातचीत</Text>
          {ownedHotels.map(h => <Card key={h.id} title={h.name} subtitle={`${h.approval_status} · नई सहायता शुरू करें`} icon="🏨" onPress={() => update('hotel_id', h.id)} />)}
          {form.hotel_id ? <Text style={styles.cardSub}>चुना हुआ होटल: {ownedHotels.find(h => h.id === form.hotel_id)?.name}</Text> : null}
        </> : null}
        {role === 'admin' && !chatThreadId ? <>
          <Text style={styles.sectionTitle}>Hotel Owner Conversations</Text>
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
          <TextInput value={chatText} onChangeText={setChatText} placeholder="अपना संदेश लिखें…" multiline style={[styles.input,{minHeight:70}]} />
          <Button title={chatAttachment ? `📎 ${chatAttachment.name}` : 'फोटो / PDF / Document जोड़ें'} onPress={chooseChatFile} color="#4267A5" />
          <Button title="संदेश भेजें" onPress={sendChat} />
        </> : null}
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
        Alert.alert('दस्तावेज़ भेज दिया गया', 'दस्तावेज़ Admin की जाँच के लिए Pending में है।');
      });
      return <>
        <Text style={styles.sectionTitle}>अपना होटल चुनें</Text>
        {ownedHotels.map(h => <Card key={h.id} title={h.name} subtitle={`${h.approval_status} · ${h.id}`} icon="🏨" onPress={() => {
          update('hotel_id', h.id); setSelectedHotelDocument(null);
          runBusy(async () => { const rows = await getMyHotelDocuments(h.id); setHotelDocumentRows(rows || []); });
        }} />)}
        {form.hotel_id ? <>
          <Text style={styles.cardSub}>दस्तावेज़ का प्रकार</Text>
          <TextInput value={documentType} onChangeText={setDocumentType} placeholder="जैसे Registration, GST, Owner ID" style={styles.input} />
          <Button title="PDF / JPG / PNG दस्तावेज़ चुनें" onPress={chooseHotelDocument} />
          {selectedHotelDocument ? <View style={styles.record}>
            <Text style={styles.cardTitle}>{selectedHotelDocument.name}</Text>
            <Text style={styles.cardSub}>{Math.round((selectedHotelDocument.size || 0) / 1024)} KB · अधिकतम 10 MB</Text>
            <Button title="Admin जाँच के लिए अपलोड करें" onPress={uploadHotelDocument} />
          </View> : null}
          <Text style={styles.sectionTitle}>मेरे अपलोड किए दस्तावेज़</Text>
          {hotelDocumentRows.map(row => <View key={row.id} style={styles.record}>
            <Text style={styles.cardTitle}>{row.document_type}</Text>
            <Text style={styles.cardSub}>स्थिति: {row.review_status || 'Pending'}</Text>
          </View>)}
        </> : <Text style={styles.empty}>दस्तावेज़ अपलोड करने से पहले होटल चुनें।</Text>}
      </>;
    }

    if (page === 'hotelPhotos' && role === 'hotel') {
      const chooseHotelPhoto = async () => {
        if (!form.hotel_id) { Alert.alert('होटल चुनें', 'पहले अपना होटल चुनें।'); return; }
        const permission = await ImagePicker.requestMediaLibraryPermissionsAsync();
        if (!permission.granted) { Alert.alert('अनुमति जरूरी', 'फोटो चुनने के लिए Gallery की अनुमति दें।'); return; }
        const picked = await ImagePicker.launchImageLibraryAsync({
          mediaTypes: ['images'], allowsEditing: false, allowsMultipleSelection: false,
          quality: 0.85
        });
        if (!picked.canceled && picked.assets?.[0]) setSelectedHotelPhoto(picked.assets[0]);
      };
      const uploadHotelPhoto = () => runBusy(async () => {
        if (!form.hotel_id || !selectedHotelPhoto?.uri) throw new Error('होटल और फोटो चुनना जरूरी है।');
        const asset = selectedHotelPhoto;
        await uploadMyHotelImage({
          hotelId: form.hotel_id, uri: asset.uri,
          fileName: asset.fileName || asset.uri.split('/').pop() || `hotel-${Date.now()}.jpg`,
          imageType: form.image_type || 'gallery', isCover: Boolean(form.is_cover)
        });
        setSelectedHotelPhoto(null);
        const rows = await getMyHotelImages(form.hotel_id);
        setHotelPhotoRows(rows || []);
        Alert.alert('फोटो भेज दी गई', 'फोटो Admin की मंजूरी के लिए Pending में है।');
      });
      return <>
        <Text style={styles.sectionTitle}>अपना होटल चुनें</Text>
        {ownedHotels.map(h => <Card key={h.id} title={h.name} subtitle={`${h.approval_status} · ${h.id}`} icon="🏨" onPress={() => { update('hotel_id', h.id); setSelectedHotelPhoto(null); runBusy(async () => { const rows = await getMyHotelImages(h.id); setHotelPhotoRows(rows || []); }); }} />)}
        {form.hotel_id ? <>
          <Text style={styles.cardSub}>चुना हुआ होटल: {ownedHotels.find(h => h.id === form.hotel_id)?.name || form.hotel_id}</Text>
          <Button title="Gallery से फोटो चुनें" onPress={chooseHotelPhoto} />
          {selectedHotelPhoto ? <View style={styles.record}>
            <Image source={{ uri: selectedHotelPhoto.uri }} style={{ width: '100%', height: 190, borderRadius: 10 }} resizeMode="cover" />
            <Text style={styles.cardSub}>{selectedHotelPhoto.fileName || 'चुनी हुई फोटो'}</Text>
            <Button title="फोटो Approval के लिए भेजें" onPress={uploadHotelPhoto} />
          </View> : null}
          <Text style={styles.sectionTitle}>मेरी अपलोड की गई फोटो</Text>
          {hotelPhotoRows.map(row => <View key={row.id} style={styles.record}>
            {row.image_url ? <Image source={{ uri: row.image_url }} style={{ width: '100%', height: 150, borderRadius: 10 }} resizeMode="cover" /> : null}
            <Text style={styles.cardSub}>स्थिति: {row.approval_status} {row.is_cover ? ' · Cover' : ''}</Text>
          </View>)}
        </> : <Text style={styles.empty}>फोटो अपलोड करने से पहले होटल चुनें।</Text>}
      </>;
    }

    if (fields.length) {
      return (
        <>
          {(page === 'rooms' || page === 'availability') && ownedHotels.map(h => <View key={h.id}>
            <Card title={h.name} subtitle={`ID: ${h.id} · ${h.approval_status}`} icon="🏨" onPress={() => update('hotel_id', h.id)} />
            {page === 'availability' && (h.hotel_rooms || []).map(r => <Card key={r.id} title={`${r.room_type} · ${r.total_inventory} rooms`} subtitle={`Room ID: ${r.id}`} icon="🛏️" onPress={() => update('room_id', r.id)} />)}
          </View>)}
          {page === 'publishTrip' && ownedVehicles.map(v => <Card key={v.id} title={`${v.category} · ${v.registration_number}`} subtitle={`ID: ${v.id}`} icon="🚐" onPress={() => update('vehicle_id', v.id)} />)}
          {fields.map((f) => renderField(f, f === 'mobile' ? 'phone-pad' : (['adults','children','guests','quantity','seats','total_seats','fare_per_seat','price_per_night','total_inventory'].includes(f) ? 'numeric' : 'default')))}
          <Button title={t.submit} onPress={submit} />
        </>
      );
    }

    if (page === 'history') {
      return (
        <>
          <Button title={lang === 'hi' ? 'मेरी ऑनलाइन बुकिंग लोड करें' : 'Load my bookings'} onPress={loadHistory} />
          <Text style={styles.sectionTitle}>{t.status}</Text>
          {remoteItems.length === 0 ? <Text style={styles.empty}>अभी कोई ऑनलाइन रिकॉर्ड नहीं मिला।</Text> :
            remoteItems.map((r, i) => <View key={`${r._kind}-${r.id || i}`} style={styles.record}>
              <Text style={styles.cardTitle}>{r._kind} · {r.status || r.booking_status || '—'}</Text>
              <Text style={styles.cardSub}>{r.pickup || r.package_title || r.hotel_name || r.hotel_id || ''} {r.drop_location || ''}</Text>
              {r._kind === 'Hotel' ? <>
                <Text style={styles.cardSub}>Check-in: {r.check_in || '—'} · Check-out: {r.check_out || '—'}</Text>
                <Text style={styles.cardSub}>Guests: {r.guests || '—'} · Amount: {r.amount != null ? `₹${r.amount}` : '—'}</Text>
                {(r.hotel_booking_items || []).map((item, itemIndex) => <Text key={item.id || itemIndex} style={styles.cardSub}>• {item.room_type || item.room_id} × {item.quantity || 1}</Text>)}
                {!['cancelled','canceled','rejected','completed','checked_out'].includes(String(r.status || '').toLowerCase()) ?
                  <Button title={lang === 'hi' ? 'होटल बुकिंग रद्द करें' : 'Cancel hotel booking'} color="#B42318" onPress={() => requestHotelCancellation(r)} /> : null}
              </> : null}
              <Text style={styles.cardSub}>{r.created_at || ''}</Text>
            </View>)}
        </>
      );
    }
    if (page === 'hotelService') {
      return <><Button title={lang === 'hi' ? 'मंजूर होटल देखें' : 'Load approved hotels'} onPress={() => runBusy(async () => {
        setRemoteItems([]); const rows = await getAvailableHotels(); setRemoteItems(rows || []);
      })} />
      {remoteItems.map(h => <View key={h.id} style={styles.record}>
        <Card title={h.name} subtitle={h.address} icon="🏨" imageUri={h.cover_image_url} />
        <Text style={styles.cardSub}>उपलब्ध कमरे चुनें / Select a room type</Text>
        {(h.hotel_rooms || []).filter(r => r.active).map(room => <Card key={room.id}
          title={`${room.room_type} · ₹${room.price_per_night}/रात`}
          subtitle={`${room.total_inventory} कुल कमरे · Room ID: ${room.id}`}
          icon="🛏️" onPress={() => {
            setHotelRoomCart([{ room_id: room.id, room_type: room.room_type, quantity: 1, guests: 1 }]);
            setForm({ hotel_id: h.id, room_id: room.id, room_type: room.room_type, guests: '1', quantity: '1', payment_method: 'pay_at_hotel' });
            setPage('hotelBooking');
          }} />)}
        {!(h.hotel_rooms || []).some(r => r.active) ? <Text style={styles.empty}>अभी कोई सक्रिय कमरा उपलब्ध नहीं है।</Text> : null}
      </View>)}</>;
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
        <Text style={styles.sectionTitle}>होटल बुकिंग · एक से अधिक कमरे चुनें</Text>
        {['check_in','check_out','guests'].map(f => renderField(f, f === 'guests' ? 'numeric' : 'default'))}
        <Text style={styles.sectionTitle}>कमरे जोड़ें</Text>
        {availableRoomChoices.map(room => <Card key={room.id} title={`${room.room_type} · ₹${room.price_per_night || '—'}/रात`} subtitle={`कुल ${room.total_inventory} कमरे`} icon="🛏️" onPress={() => addRoomToCart(room)} />)}
        <Text style={styles.sectionTitle}>आपकी चुनी हुई Room List</Text>
        {hotelRoomCart.map(item => <View key={item.room_id} style={styles.record}>
          <Text style={styles.cardTitle}>{item.room_type}</Text>
          <Text style={styles.cardSub}>कमरों की संख्या: {item.quantity}</Text>
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            <Button title="−" color="#4267A5" onPress={() => changeCartQty(item.room_id, -1)} />
            <Button title="+" color="#087A45" onPress={() => changeCartQty(item.room_id, 1)} />
            <Button title="हटाएँ" color="#B3261E" onPress={() => removeCartRoom(item.room_id)} />
          </View>
        </View>)}
        {!hotelRoomCart.length ? <Text style={styles.empty}>बुकिंग के लिए कम से कम एक कमरा जोड़ें।</Text> : null}
        <Button title={t.submit} onPress={submit} disabled={!hotelRoomCart.length} />
      </>;
    }
    if (page === 'sharingSearch') {
      return <>{remoteItems.map(trip => <Card key={trip.id} title={`${trip.pickup} → ${trip.drop_location}`} subtitle={`${trip.departure_at} · ${trip.available_seats} सीट · ₹${trip.fare_per_seat}`} icon="🚐" onPress={() => runBusy(async () => {
        await bookSharingSeats(trip.id, Number(form.seats || 1));
        Alert.alert('सीट बुकिंग अनुरोध भेजा गया', 'Booking history में स्थिति देखें।');
      })} />)}
      {renderField('seats', 'numeric')}</>;
    }
    if (page === 'rides' || page === 'documents' || page === 'earnings' || page === 'bookings') {
      return <View style={styles.infoBox}><Text style={styles.infoText}>{t.coming}</Text></View>;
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
        <Text style={styles.sectionTitle}>होटल और कमरा चुनें</Text>
        {(ownedHotels || []).map(h => <View key={h.id} style={styles.record}>
          <Text style={styles.cardTitle}>{h.name}</Text>
          {(h.hotel_rooms || []).map(r => <Card key={r.id}
            title={`${r.room_type} · कुल ${r.total_inventory} कमरे`}
            subtitle={`₹${r.price_per_night || '—'} प्रति रात`}
            icon="🛏️" onPress={() => {
              setForm(old => ({ ...old, hotel_id: h.id, room_id: r.id, date: old.date || new Date().toISOString().slice(0, 10), available_count: String(r.total_inventory) }));
              setRoomInventoryRows([]);
              runBusy(async () => { const rows = await getMyRoomInventory(r.id, new Date().toISOString().slice(0, 10), 30); setRoomInventoryRows(rows || []); });
            }} />)}
        </View>)}
        {selectedRoom ? <>
          <Text style={styles.sectionTitle}>चुना हुआ कमरा: {selectedRoom.room_type}</Text>
          {renderField('date')}
          {renderField('available_count', 'numeric')}
          {renderField('price_override', 'numeric')}
          <Text style={styles.cardSub}>तारीख YYYY-MM-DD में डालें। उपलब्ध कमरों की संख्या 0 से {selectedRoom.total_inventory} के बीच रखें। खाली Price Override का अर्थ सामान्य कमरे का किराया रहेगा।</Text>
          <Button title="इस तारीख की उपलब्धता सेव करें" onPress={submit} />
          <Button title="अगले 30 दिनों की उपलब्धता देखें" onPress={loadInventory} color="#4267A5" />
          <Text style={styles.sectionTitle}>अगले 30 दिनों के रिकॉर्ड</Text>
          {roomInventoryRows.length ? roomInventoryRows.map(row => <View key={row.id || row.stay_date} style={styles.record}>
            <Text style={styles.cardTitle}>{row.stay_date}</Text>
            <Text style={styles.cardSub}>उपलब्ध कमरे: {row.available_count} {row.price_override != null ? `· विशेष किराया ₹${row.price_override}` : ''}</Text>
          </View>) : <Text style={styles.empty}>इस अवधि में inventory record नहीं मिला। नई तारीख की उपलब्धता ऊपर से सेव करें।</Text>}
        </> : <Text style={styles.empty}>उपलब्धता बदलने के लिए ऊपर किसी कमरे को चुनें।</Text>}
      </>;
    }
    if (page === 'availability') {
      return <View style={styles.infoBox}><Text style={styles.infoText}>{t.coming}</Text></View>;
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

  const isHome = page === 'home';
  const isPanel = page === 'panel';

  return (
    <SafeAreaView style={styles.safe}>
      <StatusBar backgroundColor={DARK} barStyle="light-content" />

      <View style={styles.topBar}>
        <Text style={styles.brandSmall}>DEVBOOMI SAFAR</Text>
        <TouchableOpacity
          style={styles.langButton}
          onPress={() => setLang(lang === 'hi' ? 'en' : 'hi')}
        >
          <Text style={styles.langText}>{t.language}</Text>
        </TouchableOpacity>
      </View>

      <ScrollView contentContainerStyle={styles.scroll}>
        {isHome ? (
          <>
            <Header title={t.title} />
            <View style={styles.welcome}>
              <Text style={styles.welcomeTitle}>{t.welcome} 🙏</Text>
              <Text style={styles.welcomeSub}>{t.tagline}</Text>
            </View>
            <Text style={styles.sectionTitle}>{t.choose}</Text>
            <View style={styles.infoBox}>
              <Text style={styles.cardTitle}>{sessionUser ? `लॉगिन: ${sessionUser.phone || sessionUser.id}` : 'मोबाइल OTP लॉगिन'}</Text>
              {!sessionUser ? <>
                <TextInput style={styles.input} placeholder="+919876543210" keyboardType="phone-pad" value={authPhone} onChangeText={setAuthPhone} />
                {otpSent && <TextInput style={styles.input} placeholder="OTP" keyboardType="number-pad" value={authCode} onChangeText={setAuthCode} />}
                <Button title={otpSent ? 'OTP सत्यापित करें' : 'OTP भेजें'} onPress={otpSent ? confirmLoginOtp : sendLoginOtp} />
              </> : <Button title="Logout" onPress={() => runBusy(async () => { await signOut(); setSessionUser(null); })} color="#777" />}
              {!isSupabaseConfigured && <Text style={styles.cardSub}>Supabase URL/key configure करें।</Text>}
            </View>

            {Object.keys(menu).map(r => (
              <Card
                key={r}
                title={label(panelTitle[r])}
                subtitle={r === 'admin' ? 'Owner / Operator' : ''}
                icon={
                  r === 'customer' ? '👤' :
                  r === 'driver' ? '🚕' :
                  r === 'hotel' ? '🏨' : '🛡️'
                }
                onPress={() => {
                  setRole(r);
                  go('panel');
                }}
              />
            ))}
          </>
        ) : isPanel ? (
          <>
            <Header title={label(panelTitle[role])} />
            <Text style={styles.sectionTitle}>{t.choose}</Text>
            {menu[role].map(k => (
              <Card
                key={k}
                title={label(k)}
                icon={icons[k] || '📌'}
                onPress={() => {
                  if (role === 'admin' && ['dashboard','approvals','hotelPhotoReview','hotelDocumentReview','fares','bookings','reports','complaints','users','ads','adminUsers'].includes(k)) {
                    loadAdminSection(k === 'reports' ? 'bookings' : k);
                  } else if (role === 'hotel' && k === 'bookings') {
                    runBusy(async () => { const rows = await getMyHotelOwnerBookings(); setRoleItems(rows || []); go('hotelOwnerBookings'); });
                  } else if (k === 'supportChat' && role === 'admin') {
                    openHotelChat();
                  } else if (k === 'supportChat' && role === 'hotel') {
                    runBusy(async () => { const rows = await getMyHotels(); setOwnedHotels(rows || []); const threads = await getHotelSupportThreads(); setChatThreads(threads || []); go('supportChat'); });
                  } else if (role === 'hotel' && (k === 'rooms' || k === 'availability' || k === 'hotelPhotos' || k === 'hotelDocuments')) {
                    runBusy(async () => { const rows = await getMyHotels(); setOwnedHotels(rows || []); go(k); });
                  } else if (role === 'driver' && k === 'publishTrip') {
                    runBusy(async () => { const rows = await getMyVehicles(); setOwnedVehicles(rows || []); go('publishTrip'); });
                  } else {
                    go(k);
                  }
                }}
              />
            ))}
            {role === 'customer' && (
              <Button
                title={t.emergency + ' · 112'}
                color="#C62828"
                onPress={() => Alert.alert(
                  t.emergency,
                  lang === 'hi'
                    ? 'आपातकाल में 112 पर कॉल करें।'
                    : 'Call 112 in an emergency.'
                )}
              />
            )}
          </>
        ) : (
          <>
            <Header title={label(page)} />
            {renderForm()}
          </>
        )}

        {!isHome && (
          <Button
            title={t.back}
            color={GREEN}
            onPress={() => {
              if (page === 'panel') {
                go('home');
              } else {
                go('panel');
              }
            }}
          />
        )}
      </ScrollView>

      <View style={styles.footer}>
        <Text style={styles.footerText}>DEVBOOMI SAFAR • Uttarakhand</Text>
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: '#F2F8F4'
  },
  topBar: {
    backgroundColor: DARK,
    paddingHorizontal: 16,
    paddingVertical: 13,
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center'
  },
  brandSmall: {
    color: 'white',
    fontWeight: 'bold',
    fontSize: 17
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
    paddingBottom: 30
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
    color: '#E6FFF0',
    fontSize: 14,
    marginTop: 7
  },
  welcome: {
    backgroundColor: '#DCEFE3',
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
    color: '#355D46',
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
    borderColor: '#E2EEE6'
  },
  cardIcon: {
    fontSize: 27,
    marginRight: 14
  },
  cardImage: {
    width: 76, height: 76, borderRadius: 10, marginRight: 14, backgroundColor: '#E8EFEA'
  },
  cardTitle: {
    color: '#183B28',
    fontSize: 16,
    fontWeight: 'bold'
  },
  cardSub: {
    color: '#687B6E',
    fontSize: 12,
    marginTop: 5
  },
  arrow: {
    fontSize: 27,
    color: GREEN,
    marginLeft: 8
  },
  button: {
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
  fieldWrap: {
    marginBottom: 13
  },
  fieldLabel: {
    fontSize: 14,
    color: DARK,
    fontWeight: 'bold',
    marginBottom: 6
  },
  input: {
    backgroundColor: 'white',
    borderWidth: 1,
    borderColor: '#BCD4C4',
    borderRadius: 10,
    paddingHorizontal: 13,
    paddingVertical: 12,
    fontSize: 15,
    color: '#183B28'
  },
  infoBox: {
    padding: 20,
    backgroundColor: 'white',
    borderRadius: 12,
    marginVertical: 15
  },
  infoText: {
    color: '#365C43',
    fontSize: 15,
    textAlign: 'center'
  },
  empty: {
    padding: 18,
    color: '#687B6E',
    textAlign: 'center'
  },
  chatBox: { backgroundColor: '#F3F6F4', borderRadius: 12, padding: 10, marginVertical: 8 },
  chatBubble: { maxWidth: '88%', backgroundColor: '#FFFFFF', borderRadius: 12, padding: 10, marginVertical: 5, borderWidth: 1, borderColor: '#DCE7DF' },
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
