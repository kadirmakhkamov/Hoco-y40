//
//  FCBridge.h
//  Soatim
//
//  FitCloudKit (Hoco Y40 / FitCloudPro platformasi) uchun Objective-C ko'prik.
//  Barcha SDK chaqiruvlari shu yerdan o'tadi, Swift tomoni faqat oddiy
//  turlar (String, NSNumber, Dictionary) bilan ishlaydi.
//

#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

/// Barcha SDK hodisalari shu nom bilan e'lon qilinadi.
/// userInfo["event"] — hodisa turi (masalan "connected", "ready", "findPhone").
FOUNDATION_EXPORT NSString *const FCBridgeEventNotification;

typedef void (^FCDoneBlock)(BOOL ok, NSError *_Nullable error);

@interface FCBridge : NSObject

#pragma mark - Ishga tushirish

/// SDK'ni ishga tushiradi (bir marta chaqiriladi).
+ (void)start NS_SWIFT_NAME(start());

/// SDK versiyasi.
+ (NSString *)sdkVersion NS_SWIFT_NAME(sdkVersion());

#pragma mark - Qidirish, ulanish, bog'lash

+ (void)startScan NS_SWIFT_NAME(startScan());
+ (void)stopScan NS_SWIFT_NAME(stopScan());

/// Topilgan qurilmaga ulanadi (UUID bo'yicha).
+ (BOOL)connectDeviceWithUUID:(NSString *)uuid NS_SWIFT_NAME(connectDevice(uuid:));

/// Ulangan soatni foydalanuvchiga bog'laydi.
/// force = YES bo'lsa, soat boshqa ilovaga bog'langan bo'lsa ham qayta bog'laydi.
+ (void)bindUser:(NSString *)userId
           force:(BOOL)force
      completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(bindUser(_:force:completion:));

+ (void)unbindWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(unbind(completion:));
+ (void)ignoreConnectedDevice NS_SWIFT_NAME(ignoreConnectedDevice());
+ (void)disconnect NS_SWIFT_NAME(disconnect());

/// Oxirgi bog'langan soatga qayta ulanishga urinadi.
+ (BOOL)reconnectLastDevice NS_SWIFT_NAME(reconnectLastDevice());

/// Bluetooth o'chiq bo'lsa tizim ogohlantirishini ko'rsatadi.
+ (void)showBluetoothPowerAlert NS_SWIFT_NAME(showBluetoothPowerAlert());

#pragma mark - Holat

+ (BOOL)isConnected NS_SWIFT_NAME(isConnected());
+ (BOOL)isConnecting NS_SWIFT_NAME(isConnecting());
+ (BOOL)isReady NS_SWIFT_NAME(isReady());
+ (BOOL)isBound NS_SWIFT_NAME(isBound());
/// 0 yo'q, 1 bog'lanmoqda, 2 bog'langan, 3 xato, 4 uzilmoqda, 5 boshqa telefon egallagan
+ (NSInteger)bindStatus NS_SWIFT_NAME(bindStatus());
/// Bluetooth holati: 5 = yoniq (FITCLOUDBLECENTRALSTATE xom qiymati)
+ (NSInteger)bluetoothState NS_SWIFT_NAME(bluetoothState());
+ (BOOL)isBluetoothPoweredOn NS_SWIFT_NAME(isBluetoothPoweredOn());
/// Oxirgi ulangan qurilma: name, mac, uuid, chip, project, firmware
+ (nullable NSDictionary<NSString *, id> *)lastDevice NS_SWIFT_NAME(lastDevice());

#pragma mark - Qurilma ma'lumotlari

/// Kalit–qiymat ko'rinishidagi qurilma ma'lumotlari (chip, proshivka, MAC...).
+ (NSArray<NSArray<NSString *> *> *)deviceInfoRows NS_SWIFT_NAME(deviceInfoRows());
/// Soat qo'llaydigan apparat funksiyalari (puls, SpO2, ...), o'zbekcha nomlar.
+ (NSArray<NSString *> *)hardwareFeatureNames NS_SWIFT_NAME(hardwareFeatureNames());
/// Proshivkadagi barcha BOOL imkoniyat bayroqlari: [{name, value}]
+ (NSArray<NSDictionary<NSString *, id> *> *)firmwareFlags NS_SWIFT_NAME(firmwareFlags());
/// Bitta proshivka bayrog'ini o'qiydi (masalan "allowDNDMode").
+ (BOOL)firmwareFlag:(NSString *)name NS_SWIFT_NAME(firmwareFlag(_:));
/// Apparat funksiyasi: heartRate, spo2, bloodPressure, weather, ecg, temperature,
/// womenHealth, stress, gps, screenVibrate, sportsMode, respiratoryRate
+ (BOOL)hasHardwareFeature:(NSString *)key NS_SWIFT_NAME(hasHardwareFeature(_:));
/// Chip ishlab chiqaruvchisi nomi (Realtek / Nordic / Bluetrum / Noma'lum).
+ (NSString *)chipVendorName NS_SWIFT_NAME(chipVendorName());

#pragma mark - Batareya va bugungi ma'lumot

+ (void)fetchBatteryWithCompletion:(void (^)(BOOL ok, NSInteger percent, BOOL charging))completion
    NS_SWIFT_NAME(fetchBattery(completion:));

/// Kalitlar: steps, distanceMeters, kcal, deepSleepMin, lightSleepMin, avgBPM, activeMin
+ (void)fetchTodayWithCompletion:(void (^)(BOOL ok, NSDictionary<NSString *, NSNumber *> *_Nullable data))completion
    NS_SWIFT_NAME(fetchToday(completion:));

/// Oxirgi o'lchovlar (puls, SpO2, bosim): kalitlar hr, spo2, sys, dia
+ (void)fetchLatestMeasurementsWithCompletion:(void (^)(BOOL ok, NSDictionary<NSString *, NSNumber *> *_Nullable data))completion
    NS_SWIFT_NAME(fetchLatestMeasurements(completion:));

#pragma mark - Tarixni sinxronlash

/// Soatdagi tarixiy ma'lumotlarni oladi va oddiy lug'atlarga aylantiradi.
/// Har bir namuna: kind (String), time (NSDate), value (NSNumber), value2 (NSNumber, ixtiyoriy)
+ (void)syncHistoryWithProgress:(nullable void (^)(CGFloat progress))progress
                     completion:(void (^)(BOOL ok,
                                          NSArray<NSDictionary<NSString *, id> *> *samples,
                                          NSError *_Nullable error))completion
    NS_SWIFT_NAME(syncHistory(progress:completion:));

#pragma mark - Bildirishnomalar

/// Soat qo'llaydigan ilovalar: [{id, name}]
+ (NSArray<NSDictionary<NSString *, NSString *> *> *)notificationAppCatalog NS_SWIFT_NAME(notificationAppCatalog());
+ (void)fetchEnabledNotificationAppsWithCompletion:(void (^)(BOOL ok, NSArray<NSString *> *_Nullable appIds))completion
    NS_SWIFT_NAME(fetchEnabledNotificationApps(completion:));
+ (void)setEnabledNotificationApps:(NSArray<NSString *> *)appIds
                        completion:(nullable FCDoneBlock)completion
    NS_SWIFT_NAME(setEnabledNotificationApps(_:completion:));

#pragma mark - Vaqt, til, ob-havo, afzalliklar

+ (void)syncTimeWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(syncTime(completion:));
+ (void)fetchSupportedLanguagesWithCompletion:(void (^)(NSArray<NSNumber *> *codes))completion
    NS_SWIFT_NAME(fetchSupportedLanguages(completion:));
+ (void)fetchLanguageWithCompletion:(void (^)(NSInteger code))completion NS_SWIFT_NAME(fetchLanguage(completion:));
+ (void)setLanguage:(NSInteger)code completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setLanguage(_:completion:));

/// Ob-havo lug'ati kalitlari: city, temp, min, max, type, humidity, uv, pressure, windScale, visibility,
/// forecast: [{min, max, type}]
+ (void)sendWeather:(NSDictionary<NSString *, id> *)weather
         completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(sendWeather(_:completion:));

/// Afzalliklar: rightHand, enhancedDetection, show12Hours, imperial, fahrenheit, weatherPush, vibrateOnDisconnect
+ (void)fetchPreferencesWithCompletion:(void (^)(BOOL ok, NSDictionary<NSString *, NSNumber *> *_Nullable prefs))completion
    NS_SWIFT_NAME(fetchPreferences(completion:));
+ (void)setPreferences:(NSDictionary<NSString *, NSNumber *> *)prefs
            completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setPreferences(_:completion:));

#pragma mark - Budilniklar

/// Budilnik: id, hour, minute, cycle (bit maskasi: Du=1 ... Ya=64), label, on
+ (void)fetchAlarmsWithCompletion:(void (^)(BOOL ok, NSArray<NSDictionary<NSString *, id> *> *alarms))completion
    NS_SWIFT_NAME(fetchAlarms(completion:));
+ (void)sendAlarms:(NSArray<NSDictionary<NSString *, id> *> *)alarms
        completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(sendAlarms(_:completion:));

#pragma mark - Eslatmalar va rejimlar

/// kind: "sedentary", "drink", "wristWake", "dnd", "healthMonitor"
/// Qiymatlar: on, begin, end (yarim tundan boshlab daqiqa), interval (daqiqa), lunchOff, periodOn
+ (void)fetchReminder:(NSString *)kind
           completion:(void (^)(BOOL ok, NSDictionary<NSString *, NSNumber *> *_Nullable values))completion
    NS_SWIFT_NAME(fetchReminder(_:completion:));
+ (void)setReminder:(NSString *)kind
             values:(NSDictionary<NSString *, NSNumber *> *)values
         completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setReminder(_:values:completion:));

#pragma mark - Ekran va tebranish

/// Kalitlar: brightness, brightnessValues ([NSNumber], 1-darajadan boshlab), vibration,
/// vibrationValues ([NSNumber], 0-darajadan), screenOn, screenOnValues ([NSNumber], 1-darajadan)
+ (void)fetchScreenAndVibrationWithCompletion:(void (^)(BOOL ok, NSDictionary<NSString *, id> *_Nullable values))completion
    NS_SWIFT_NAME(fetchScreenAndVibration(completion:));
+ (void)setScreenAndVibration:(NSDictionary<NSString *, NSNumber *> *)values
                   completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setScreenAndVibration(_:completion:));

#pragma mark - Profil va maqsad

+ (void)setProfileMale:(BOOL)male
                   age:(NSInteger)age
              heightCm:(double)height
              weightKg:(double)weight
            completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setProfile(male:age:heightCm:weightKg:completion:));
+ (void)setGoalSteps:(NSInteger)steps
      distanceMeters:(NSInteger)meters
                kcal:(NSInteger)kcal
             minutes:(NSInteger)minutes
          completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(setGoal(steps:distanceMeters:kcal:minutes:completion:));

#pragma mark - Amallar

+ (void)findWatchWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(findWatch(completion:));
+ (void)stopFindWatchWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(stopFindWatch(completion:));
+ (void)notifyFindPhoneRingEnded NS_SWIFT_NAME(notifyFindPhoneRingEnded());
+ (void)rebootWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(reboot(completion:));
+ (void)powerOffWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(powerOff(completion:));
+ (void)factoryResetWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(factoryReset(completion:));
/// Kamera ilovada ochilgan/yopilganini soatga bildiradi.
+ (void)notifyCameraOpen:(BOOL)open NS_SWIFT_NAME(notifyCamera(open:));

#pragma mark - Real vaqt o'lchovi

+ (void)startRealtimeHeartRate:(BOOL)heartRate
                          spo2:(BOOL)spo2
                 bloodPressure:(BOOL)bloodPressure
                    completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(startRealtime(heartRate:spo2:bloodPressure:completion:));
+ (void)stopRealtimeWithCompletion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(stopRealtime(completion:));

#pragma mark - Siferblatlar

/// Har bir slot: index, number (siferblat raqami), version, type, hidden
+ (void)fetchWatchfacesWithCompletion:(void (^)(BOOL ok,
                                                NSInteger currentSlot,
                                                NSArray<NSDictionary<NSString *, NSNumber *> *> *slots))completion
    NS_SWIFT_NAME(fetchWatchfaces(completion:));
+ (void)switchToWatchfaceSlot:(NSInteger)slot
                   completion:(nullable FCDoneBlock)completion NS_SWIFT_NAME(switchWatchface(slot:completion:));

@end

NS_ASSUME_NONNULL_END
