import { StyleSheet } from 'react-native';

// Presentation only. The legacy Admin styles and existing handlers are not mutated.
export const premium = {
  sky: '#149BD7', navy: '#102B43', orange: '#FF8A2A',
  action: '#C64C00', background: '#F3F9FD', pale: '#E6F4FC',
  border: '#D6E5EF', muted: '#50697E', white: '#FFFFFF',
  accentPale: '#FFF0DF', radius: 16,
};

const p = premium;
const shadow = { elevation: 2, shadowColor: p.navy, shadowOpacity: 0.07, shadowRadius: 7, shadowOffset: { width: 0, height: 3 } };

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
  partnerAnnouncement: { backgroundColor:p.accentPale,borderRadius:11,paddingVertical:9,paddingHorizontal:11,flexDirection:'row',alignItems:'center',overflow:'hidden',marginBottom:12,borderWidth:1,borderColor:'#F4D8B5' },
  bottomNav: { flexDirection:'row',justifyContent:'space-around',alignItems:'center',backgroundColor:p.white,borderTopWidth:1,borderTopColor:p.border,paddingTop:7,paddingBottom:7,paddingHorizontal:6 },
  navItem: { alignItems:'center',justifyContent:'center',flex:1,minHeight:50,paddingVertical:3 },
  navLabel: { color:p.navy,fontSize:11,fontWeight:'700',marginTop:3,textAlign:'center' },
});

export const premiumIconNames = Object.freeze({
  local:'taxi',outstation:'car-estate',hotelService:'bed',parcel:'package-variant-closed',
  customer:'account-circle-outline',driver:'steering',hotel:'office-building-outline',
  taxi:'taxi',personal:'car',sharing:'account-group-outline',tour:'image-filter-hdr',
  tourismExplorer:'map-marker-radius-outline',history:'clipboard-text-outline',
  notifications:'bell-outline',profile:'account-circle-outline',support:'headset',
  supportInbox:'message-text-outline',register:'clipboard-account-outline',
  driverVehicles:'car-multiple',addVehicle:'car-plus',serviceAreasDriver:'map-marker-radius-outline',
  publishTrip:'calendar-clock',publishPersonalRoute:'routes',documents:'file-document-outline',
  subscription:'card-account-details-outline',rides:'car',parcelRides:'package-variant-closed',
  earnings:'wallet-outline',hotelLocation:'map-marker-outline',rooms:'bed',
  availability:'calendar-check-outline',hotelPhotos:'image-multiple-outline',
  hotelDocuments:'file-document-outline',bookings:'calendar-clock',supportChat:'chat-outline',
  parcelHandover:'lock-outline',vehicle_owner:'car-key',
});

export function createPremiumTravelStyles(base) {
  const overrides = {
    safe:{backgroundColor:p.background},
    topBar:{backgroundColor:p.white,paddingHorizontal:14,paddingTop:6,paddingBottom:4,minHeight:48,borderBottomWidth:1,borderBottomColor:p.border},
    brandLockup:{gap:7,minHeight:42,minWidth:0,paddingHorizontal:0,paddingVertical:2},
    brandLogo:{width:43,height:43,borderRadius:6},
    brandSmall:{color:p.navy,fontSize:17,fontWeight:'900'},
    languageRow:{marginTop:0,marginBottom:9},
    langButton:{paddingHorizontal:12,paddingVertical:8,borderRadius:12,minHeight:34},
    langText:{fontSize:12,fontWeight:'800'},
    scroll:{padding:12,paddingBottom:28},
    header:{backgroundColor:p.pale,borderRadius:16,padding:15,marginBottom:12,borderWidth:1,borderColor:p.border,borderLeftWidth:4,borderLeftColor:p.sky},
    headerTitle:{fontSize:22,fontWeight:'900',color:p.navy,lineHeight:30},
    headerSub:{color:p.muted,fontSize:12,lineHeight:18,marginTop:4},
    welcome:{backgroundColor:p.pale,borderRadius:16,padding:14,marginBottom:12,borderWidth:1,borderColor:p.border},
    welcomeTitle:{fontSize:20,fontWeight:'900',color:p.navy},
    welcomeSub:{color:p.muted,lineHeight:19},
    sectionTitle:{fontSize:17,fontWeight:'900',color:p.navy,marginTop:10,marginBottom:9,lineHeight:24},
    card:{...shadow,borderRadius:16,padding:13,marginBottom:9,borderColor:p.border,minHeight:62},
    cardIcon:{color:p.sky,fontSize:26,marginRight:10},
    cardImage:{width:68,height:68,borderRadius:10,marginRight:11},
    cardTitle:{color:p.navy,fontSize:15,fontWeight:'800',lineHeight:21},
    cardSub:{color:p.muted,fontSize:12,lineHeight:18,marginTop:5},
    arrow:{color:p.sky,fontSize:24,fontWeight:'700',marginLeft:7},
    button:{borderRadius:13,paddingVertical:13,paddingHorizontal:12,minHeight:46,marginTop:9,marginBottom:9,justifyContent:'center'},
    buttonText:{fontSize:15,fontWeight:'800',lineHeight:21,textAlign:'center'},
    fieldWrap:{marginBottom:12},
    fieldLabel:{fontSize:13,fontWeight:'800',color:p.navy,marginBottom:6,lineHeight:19},
    fieldHint:{fontSize:12,lineHeight:18,color:p.muted},
    input:{minHeight:47,borderColor:p.border,borderRadius:11,backgroundColor:p.white,paddingHorizontal:12,paddingVertical:10,fontSize:15,color:p.navy},
    infoBox:{...shadow,backgroundColor:p.white,padding:15,borderRadius:16,marginVertical:10,borderWidth:1,borderColor:p.border},
    infoText:{color:p.muted,fontSize:14,lineHeight:20},
    record:{...shadow,backgroundColor:p.white,borderRadius:16,padding:13,marginBottom:10,borderWidth:1,borderColor:p.border},
    empty:{color:p.muted,padding:17,lineHeight:20},
    footer:{backgroundColor:p.white,padding:6},
    footerText:{color:p.muted,fontSize:10},
  };
  return StyleSheet.create(Object.fromEntries(Object.entries(base).map(([key,value]) =>
    [key,overrides[key] ? StyleSheet.flatten([value,overrides[key]]) : value])));
}

