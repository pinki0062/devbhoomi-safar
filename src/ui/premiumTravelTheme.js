import { StyleSheet } from 'react-native';

// Shared visual design. No routing, eligibility or business logic.
export const premium = {
  sky: '#149BD7', navy: '#102B43', orange: '#FF8A2A',
  action: '#BD4D00', background: '#FFFFFF', pale: '#E6F4FC',
  border: '#CFE7F6', muted: '#50697E', white: '#FFFFFF',
  accentPale: '#FFF0DF', radius: 16,
};

const p = premium;
const shadow = { elevation: 1, shadowColor: p.navy, shadowOpacity: 0.06, shadowRadius: 4, shadowOffset: { width: 0, height: 2 } };

export const premiumLayout = StyleSheet.create({
  cardIconBox: { width: 44, height: 44, borderRadius: 13, backgroundColor:p.pale, alignItems:'center', justifyContent:'center', marginRight:12, flexShrink:0 },
  panelGrid: { flexDirection:'row', flexWrap:'wrap', justifyContent:'space-between', alignItems:'stretch', gap:10 },
  panelTile: { width:'48%', minHeight:106, alignItems:'flex-start', justifyContent:'space-between', flexDirection:'column', padding:12, marginBottom:0 },
  tileIcon: { marginRight:0, marginBottom:8 },
  tileBody: { flex:1, width:'100%' },
  tileTitle: { fontSize:14, lineHeight:20 },
  tileArrow: { alignSelf:'flex-end', position:'absolute', top:10, right:12 },
  panelSummary: { backgroundColor:p.white, borderColor:p.border, borderWidth:1, borderRadius:16, padding:14, marginBottom:12, ...shadow },
  summaryRow: { flexDirection:'row', alignItems:'center', gap:9, flexWrap:'wrap' },
  summaryTitle: { fontSize:15, fontWeight:'800', color:p.navy },
  summaryText: { fontSize:13, lineHeight:19, color:p.muted, marginTop:5 },
  hero: { borderRadius:18, overflow:'hidden', marginBottom:13, backgroundColor:p.navy, minHeight:112, justifyContent:'flex-end' },
  heroShade: { ...StyleSheet.absoluteFillObject, backgroundColor:'rgba(8,32,53,0.57)' },
  heroContent: { padding:17, paddingBottom:14 },
  heroTitle: { fontSize:23, fontWeight:'900', color:p.white, lineHeight:31 },
  heroSub: { color:'#ECF7FD', fontSize:12, lineHeight:18, marginTop:4 },
  formGroup: { borderWidth:1, borderColor:p.border, borderRadius:18, backgroundColor:p.white, padding:13, marginVertical:8, ...shadow },
  groupTitle: { color:p.navy, fontSize:15, lineHeight:21, fontWeight:'800', marginTop:4, marginBottom:12, borderBottomWidth:1, borderBottomColor:p.border, paddingBottom:7 },
  tripTabs: { flexDirection:'row', borderRadius:13, padding:4, backgroundColor:p.pale, gap:4, marginBottom:8 },
  tripTab: { flex:1, alignItems:'center', justifyContent:'center', paddingVertical:10, paddingHorizontal:5, borderRadius:10, minHeight:46 },
  tripTabSelected: { backgroundColor:p.white, borderColor:p.sky, borderWidth:1 },
  tripText: { color:p.navy, fontSize:14, fontWeight:'800', textAlign:'center' },
  tripDisabled: { color:'#617486', textAlign:'center', fontSize:11, marginTop:3 },
  homeService: { width:'48%', minWidth:0, backgroundColor:p.white,borderRadius:16,paddingHorizontal:11,paddingVertical:12,borderWidth:1,borderColor:p.border,minHeight:128,alignItems:'flex-start',justifyContent:'space-between',...shadow },
  serviceIcon: { width:44,height:44,borderRadius:13,backgroundColor:p.pale,alignItems:'center',justifyContent:'center' },
  homeServiceTitle: { color:p.navy,fontSize:15,fontWeight:'900',lineHeight:21,marginTop:8 },
  homeServiceSub: { color:p.muted,fontSize:11,lineHeight:16,marginTop:4 },
  homeServiceAction: { color:p.action,fontSize:11,fontWeight:'800' },
  homeServiceStatus: { fontSize:10,fontWeight:'800',lineHeight:14 },
  taxiPromo: { backgroundColor:p.white,borderRadius:18,borderWidth:1,borderColor:p.border,paddingHorizontal:13,paddingVertical:11,marginBottom:10,minHeight:108,flexDirection:'row',alignItems:'center',justifyContent:'space-between',overflow:'hidden',...shadow },
  homeAnnouncement: { backgroundColor:p.pale,borderRadius:11,paddingVertical:9,paddingHorizontal:11,flexDirection:'row',alignItems:'center',overflow:'hidden',marginBottom:10,borderWidth:1,borderColor:p.border },
  partnerAnnouncement: { backgroundColor:p.pale,borderRadius:11,paddingVertical:9,paddingHorizontal:11,flexDirection:'row',alignItems:'center',overflow:'hidden',marginBottom:12,borderWidth:1,borderColor:p.border },
  adminSectionTitle:{backgroundColor:p.white,borderBottomWidth:1,borderBottomColor:p.border,paddingVertical:8,paddingHorizontal:4},
  adminRecord:{backgroundColor:p.white,borderRadius:14,borderWidth:1,borderColor:p.border,...shadow},
  adminCard:{backgroundColor:p.white,borderRadius:14,borderWidth:1,borderColor:p.border,...shadow},
  mainColumn:{width:'100%',maxWidth:980,alignSelf:'center'},
  notification:{width:44,height:44,alignItems:'center',justifyContent:'center',borderWidth:1,borderColor:p.border,borderRadius:13,backgroundColor:p.white},
  bottomNav: { flexShrink:0, flexDirection:'row',justifyContent:'space-around',alignItems:'center',backgroundColor:p.white,borderTopWidth:1,borderTopColor:p.border,paddingTop:7,paddingBottom:7,paddingHorizontal:6 },
  navItem: { minWidth:0,alignItems:'center',justifyContent:'center',flex:1,minHeight:50,paddingVertical:3 },
  navLabel: { color:p.navy,fontSize:11,fontWeight:'700',marginTop:3,textAlign:'center' },
});

export const premiumIconNames = Object.freeze({
  local:'taxi',outstation:'car-estate',hotelService:'bed',parcel:'package-variant-closed',
  customer:'account-circle-outline',driver:'steering',hotel:'office-building-outline',
  taxi:'taxi',personal:'car',sharing:'account-group-outline',tour:'image-filter-hdr',
  tourismExplorer:'map-marker-radius-outline',history:'clipboard-text-outline',
  notifications:'bell-outline',profile:'account-circle-outline',support:'headset',
  supportInbox:'message-text-outline',register:'clipboard-account-outline',
  driverVehicles:'car-multiple',addVehicle:'car-outline',serviceAreasDriver:'map-marker-radius-outline',
  publishTrip:'calendar-clock',publishPersonalRoute:'routes',documents:'file-document-outline',
  subscription:'card-account-details-outline',rides:'car',parcelRides:'package-variant-closed',
  earnings:'wallet-outline',hotelLocation:'map-marker-outline',rooms:'bed',
  availability:'calendar-check-outline',hotelPhotos:'image-multiple-outline',
  hotelDocuments:'file-document-outline',bookings:'calendar-clock',supportChat:'chat-outline',
  parcelHandover:'lock-outline',vehicle_owner:'car-key',
  dashboard:'view-dashboard-outline',adminMessages:'message-text-outline',ads:'bullhorn-outline',aiAds:'image-edit-outline',
  driverManagement:'account-group-outline',vehicleManagement:'car-multiple',hotelManagement:'office-building-outline',
  serviceControls:'tune',fares:'currency-inr',routeFares:'map-marker-path',reports:'chart-box-outline',safety:'shield-alert-outline',
  complaints:'message-alert-outline',users:'account-group-outline',adminUsers:'shield-account-outline',rules:'file-document-outline',
  documentExpiry:'calendar-alert',driverDocumentReview:'file-document-check-outline',driverVehicleReview:'car-info',
  hotelPhotoReview:'image-check-outline',hotelDocumentReview:'file-document-check-outline',approvals:'check-decagram-outline',
  seatLayouts:'seat-passenger',vehicleOwnerReview:'account-check-outline',sharingBookings:'account-group-outline',
  paymentGateway:'credit-card-outline',subscriptionPayments:'cash-multiple',settings:'cog-outline',serviceAreas:'map-outline',
  tourismDestinations:'map-marker-multiple-outline',tourPackages:'image-filter-hdr',parcelBookings:'package-variant-closed',auditLogs:'clipboard-text-outline',
});

export function createPremiumTravelStyles(base) {
  const overrides = {
    safe:{backgroundColor:p.background},
    topBar:{flexWrap:'wrap',flexShrink:0,backgroundColor:p.white,paddingHorizontal:14,paddingTop:6,paddingBottom:4,minHeight:48,borderBottomWidth:1,borderBottomColor:p.border},
    brandLockup:{gap:7,minHeight:42,minWidth:0,flexShrink:1,paddingHorizontal:0,paddingVertical:2},
    brandLogo:{width:37,height:37,borderRadius:6},
    brandSmall:{color:p.navy,fontSize:16,fontWeight:'800',flexShrink:1},
    languageRow:{marginTop:0,marginBottom:9},
    langButton:{paddingHorizontal:12,paddingVertical:8,borderRadius:12,minHeight:34},
    langText:{fontSize:12,fontWeight:'800'},
    scroll:{padding:12,paddingBottom:28},
    header:{backgroundColor:p.white,borderRadius:16,padding:15,marginBottom:12,borderWidth:1,borderColor:p.border,borderLeftWidth:1,borderLeftColor:p.border},
    headerTitle:{fontSize:22,fontWeight:'900',color:p.navy,lineHeight:30},
    headerSub:{color:p.muted,fontSize:12,lineHeight:18,marginTop:4},
    welcome:{backgroundColor:p.white,borderRadius:16,padding:14,marginBottom:12,borderWidth:1,borderColor:p.border},
    welcomeTitle:{fontSize:20,fontWeight:'900',color:p.navy},
    welcomeSub:{color:p.muted,lineHeight:19},
    sectionTitle:{fontSize:17,fontWeight:'900',color:p.navy,marginTop:10,marginBottom:9,lineHeight:24},
    card:{...shadow,backgroundColor:p.white,borderRadius:16,padding:13,marginBottom:9,borderColor:p.border,minHeight:62},
    cardIcon:{color:p.sky,fontSize:26,marginRight:10},
    cardImage:{width:68,height:68,borderRadius:10,marginRight:11},
    cardTitle:{color:p.navy,fontSize:15,fontWeight:'800',lineHeight:21},
    cardSub:{color:p.muted,fontSize:12,lineHeight:18,marginTop:5},
    arrow:{color:p.sky,fontSize:24,fontWeight:'700',marginLeft:7},
    button:{minWidth:0,maxWidth:'100%',borderRadius:13,paddingVertical:13,paddingHorizontal:12,minHeight:46,marginTop:9,marginBottom:9,justifyContent:'center'},
    buttonText:{fontSize:15,fontWeight:'800',lineHeight:21,textAlign:'center'},
    fieldWrap:{marginBottom:12},
    fieldLabel:{fontSize:13,fontWeight:'800',color:p.navy,marginBottom:6,lineHeight:19},
    fieldHint:{fontSize:12,lineHeight:18,color:p.muted},
    input:{minWidth:0,maxWidth:'100%',minHeight:47,borderColor:p.border,borderRadius:11,backgroundColor:p.white,paddingHorizontal:12,paddingVertical:10,fontSize:15,color:p.navy},
    infoBox:{...shadow,backgroundColor:p.white,padding:15,borderRadius:16,marginVertical:10,borderWidth:1,borderColor:p.border},
    infoText:{color:p.muted,fontSize:14,lineHeight:20},
    record:{...shadow,backgroundColor:p.white,borderRadius:16,padding:13,marginBottom:10,borderWidth:1,borderColor:p.border},
    empty:{color:p.muted,padding:17,lineHeight:20},
    footer:{flexShrink:0,backgroundColor:p.white,padding:6},
    footerText:{color:p.muted,fontSize:10},
  };
  return StyleSheet.create(Object.fromEntries(Object.entries(base).map(([key,value]) =>
    [key,overrides[key] ? StyleSheet.flatten([value,overrides[key]]) : value])));
}


// Shared registration visual primitives; form fields and role logic remain in
// their existing screens. Error/danger semantics intentionally stay red.
export const registrationBase = Object.freeze({
 card:{borderWidth:1,borderColor:p.border,borderRadius:14,padding:14,backgroundColor:p.white,gap:8,...shadow},
 title:{fontSize:21,fontWeight:'800',color:p.navy},heading:{fontSize:15,fontWeight:'800',color:p.navy,marginTop:7},
 note:{fontSize:13,lineHeight:19,color:p.muted},
 input:{borderWidth:1,borderColor:p.border,borderRadius:11,minHeight:46,padding:10,color:p.navy,backgroundColor:p.white},
 row:{flexDirection:'row',flexWrap:'wrap',gap:6},
 action:{padding:12,borderRadius:11,backgroundColor:p.action,alignItems:'center'},
 selected:{backgroundColor:p.accentPale,borderWidth:1,borderColor:p.action},
 actionText:{fontWeight:'700',color:p.white},
 slot:{padding:10,borderWidth:1,borderColor:p.border,borderRadius:12,gap:8,backgroundColor:p.white},
 error:{color:'#B3261E',fontWeight:'700'},
});
