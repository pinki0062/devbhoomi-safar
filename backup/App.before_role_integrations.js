
import React, { useState, useEffect } from 'react';
import {
  View, Text, TextInput, ScrollView, TouchableOpacity,
  StyleSheet, SafeAreaView, StatusBar, Alert
} from 'react-native';
import { supabase, isSupabaseConfigured } from './src/services/supabase';
import {
  requestOtp, verifyOtp, signOut, upsertMyProfile,
  createTaxiBooking, listApprovedTourPackages, createTourBooking,
  createParcelBooking, createComplaint, getMyTaxiBookings,
  getMyHotelBookings, getMyTourBookings, getMyParcelBookings,
  getAvailableHotels, getAvailableSharedTrips, createHotelBooking,
  cancelHotelBooking, createSharedTaxiTrip, bookSharingSeats,
  cancelSharingBooking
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
    rides: 'राइड रिक्वेस्ट',
    earnings: 'कमाई और भुगतान',
    documents: 'डॉक्यूमेंट',
    rooms: 'कमरे और किराया',
    availability: 'कमरे की उपलब्धता',
    bookings: 'बुकिंग प्रबंधन',
    approvals: 'ड्राइवर और होटल अप्रूवल',
    fares: 'किराया प्रबंधन',
    users: 'यूजर प्रबंधन',
    ads: 'विज्ञापन प्रबंधन',
    reports: 'रिपोर्ट और कमाई',
    settings: 'सेटिंग',
    name: 'पूरा नाम',
    mobile: 'मोबाइल नंबर',
    pickup: 'पिकअप स्थान',
    drop: 'ड्रॉप स्थान',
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
    rides: 'Ride Requests',
    earnings: 'Earnings & Payments',
    documents: 'Documents',
    rooms: 'Rooms & Rates',
    availability: 'Room Availability',
    bookings: 'Manage Bookings',
    approvals: 'Driver & Hotel Approvals',
    fares: 'Fare Management',
    users: 'User Management',
    ads: 'Advertisement Management',
    reports: 'Reports & Revenue',
    settings: 'Settings',
    name: 'Full Name',
    mobile: 'Mobile Number',
    pickup: 'Pickup Location',
    drop: 'Drop Location',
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
  driver: ['register', 'documents', 'rides', 'earnings', 'support'],
  hotel: ['register', 'rooms', 'availability', 'bookings', 'earnings', 'support'],
  admin: ['approvals', 'fares', 'users', 'bookings', 'ads', 'reports', 'settings']
};

const icons = {
  taxi: '🚕', local: '🚖', outstation: '🚙',
  hotelService: '🏨', tour: '🏔️', parcel: '📦',
  history: '📋', support: '☎️', profile: '👤',
  register: '📝', documents: '📄', rides: '🚘',
  earnings: '💰', rooms: '🛏️', availability: '📅',
  bookings: '📖', approvals: '✅', fares: '💵',
  users: '👥', ads: '📢', reports: '📊',
  settings: '⚙️', personal: '🚗', sharing: '🚐'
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
        booking_type: page === 'local' ? 'local' : page,
        pickup: form.pickup, drop_location: form.drop,
        scheduled_at: scheduled.toISOString()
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
      if (form.check_out <= form.check_in) throw new Error('Check-out तारीख, check-in के बाद होनी चाहिए।');
      const items = [{ room_id: form.room_id, room_type: form.room_type, quantity: Number(form.quantity || 1), guests: Number(form.guests || 1) }];
      result = await createHotelBooking({
        hotelId: form.hotel_id, checkIn: form.check_in, checkOut: form.check_out,
        guests: Number(form.guests || 1), paymentMethod: form.payment_method || 'pay_at_hotel', items
      });
    } else if (page === 'register' && role === 'driver') {
      throw new Error('Driver registration/document verification screen अभी backend में connect नहीं है। Admin approval के बिना rides active नहीं होंगी।');
    } else {
      throw new Error('इस स्क्रीन का live backend connection अभी अगली integration में जोड़ा जाएगा।');
    }
    Alert.alert('बुकिंग अनुरोध भेजा गया', 'रिकॉर्ड backend में भेज दिया गया है। स्थिति Booking History में देखें।');
    setForm({});
    return result;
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

  const Card = ({ title, subtitle, onPress, icon }) => (
    <TouchableOpacity style={styles.card} onPress={onPress}>
      <Text style={styles.cardIcon}>{icon || '📌'}</Text>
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

    if (page === 'local' || page === 'personal' || page === 'sharing') {
      fields = ['name', 'mobile', 'pickup', 'drop', 'date', 'time', 'vehicle'];
    } else if (page === 'outstation') {
      fields = ['name', 'mobile', 'pickup', 'drop', 'date', 'time'];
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
    } else if (page === 'register') {
      fields = ['name', 'mobile', 'message'];
    } else if (page === 'rooms') {
      fields = ['name', 'mobile', 'message'];
    } else if (page === 'availability') {
      fields = ['date', 'message'];
    } else if (page === 'profile') {
      fields = ['name'];
    } else if (page === 'support') {
      fields = ['name', 'mobile', 'message'];
    } else if (page === 'fares') {
      fields = ['vehicle', 'price', 'message'];
    } else if (page === 'ads') {
      fields = ['name', 'message', 'date'];
    } else if (page === 'settings') {
      fields = ['name', 'mobile', 'message'];
    }

    if (fields.length) {
      return (
        <>
          {fields.map((f) => renderField(f, f === 'mobile' ? 'phone-pad' : (['adults','children','guests','quantity','seats'].includes(f) ? 'numeric' : 'default')))}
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
              <Text style={styles.cardSub}>{r.pickup || r.package_title || r.hotel_id || ''} {r.drop_location || ''}</Text>
              <Text style={styles.cardSub}>{r.created_at || ''}</Text>
            </View>)}
        </>
      );
    }
    if (page === 'hotelService') {
      return <><Button title={lang === 'hi' ? 'मंजूर होटल देखें' : 'Load approved hotels'} onPress={() => runBusy(async () => {
        setRemoteItems([]); const rows = await getAvailableHotels(); setRemoteItems(rows || []);
      })} />
      {remoteItems.map(h => <Card key={h.id} title={h.name} subtitle={h.address} icon="🏨" onPress={() => {
        const room = (h.hotel_rooms || []).find(x => x.active);
        if (!room) { Alert.alert('कमरा उपलब्ध नहीं', 'इस होटल में active room नहीं मिला।'); return; }
        go('hotelBooking');
        setForm({ hotel_id: h.id, room_id: room.id, room_type: room.room_type, guests: '1', quantity: '1', payment_method: 'pay_at_hotel' });
      }} />)}</>;
    }
    if (page === 'hotelBooking') {
      return <>{['check_in','check_out','guests','quantity'].map(f => {renderField(f, f === 'guests' || f === 'quantity' ? 'numeric' : 'default')})}
        <Button title={t.submit} onPress={submit} /></>;
    }
    if (page === 'sharingSearch') {
      return <>{remoteItems.map(trip => <Card key={trip.id} title={`${trip.pickup} → ${trip.drop_location}`} subtitle={`${trip.departure_at} · ${trip.available_seats} सीट · ₹${trip.fare_per_seat}`} icon="🚐" onPress={() => runBusy(async () => {
        await bookSharingSeats(trip.id, Number(form.seats || 1));
        Alert.alert('सीट बुकिंग अनुरोध भेजा गया', 'Booking history में स्थिति देखें।');
      })} />)}
      {renderField('seats', 'numeric')}</>;
    }
    if (page === 'bookings' || page === 'rides') {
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
                onPress={() => go(k)}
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
