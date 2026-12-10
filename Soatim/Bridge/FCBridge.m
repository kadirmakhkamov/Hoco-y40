//
//  FCBridge.m
//  Soatim
//

#import "FCBridge.h"
#import <UIKit/UIKit.h>
#import <FitCloudKit/FitCloudKit.h>
#import <objc/runtime.h>

NSString *const FCBridgeEventNotification = @"FCBridgeEvent";

#pragma mark - Yordamchi funksiyalar

static void FCPost(NSString *event, NSDictionary *_Nullable info) {
    NSMutableDictionary *userInfo = [NSMutableDictionary dictionaryWithDictionary:info ?: @{}];
    userInfo[@"event"] = event;
    dispatch_block_t post = ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:FCBridgeEventNotification
                                                            object:nil
                                                          userInfo:userInfo];
    };
    if ([NSThread isMainThread]) {
        post();
    } else {
        dispatch_async(dispatch_get_main_queue(), post);
    }
}

/// SDK javoblarini har doim asosiy oqimga qaytaradi.
static void FCMain(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

static FitCloudCompletionHandler FCWrap(FCDoneBlock _Nullable completion) {
    return ^(BOOL success, NSError *_Nullable error) {
        if (completion) {
            FCMain(^{ completion(success, error); });
        }
    };
}

static NSString *FCChipName(FITCLOUDCHIPVENDOR vendor) {
    switch (vendor) {
        case FITCLOUDCHIPVENDOR_REALTEK: return @"Realtek";
        case FITCLOUDCHIPVENDOR_NORDIC: return @"Nordic";
        case FITCLOUDCHIPVENDOR_BLUETRUM: return @"Bluetrum";
        default: return @"Noma'lum";
    }
}

static NSString *FCSoCName(FitCloudSoCPlatformSeries series) {
    switch (series) {
        case FitCloudSoCPlatformSeriesRealtek: return @"Realtek";
        case FitCloudSoCPlatformSeriesRealtek8762d: return @"Realtek 8762D";
        case FitCloudSoCPlatformSeriesRealtek8762c: return @"Realtek 8762C";
        case FitCloudSoCPlatformSeriesRealtek87x3: return @"Realtek 87x3";
        case FitCloudSoCPlatformSeriesBluetrum: return @"Bluetrum";
        case FitCloudSoCPlatformSeriesBluetrum568x: return @"Bluetrum 568x";
        case FitCloudSoCPlatformSeriesBluetrum579x: return @"Bluetrum 579x";
        case FitCloudSoCPlatformSeriesNordic: return @"Nordic";
        default: return @"Noma'lum";
    }
}

static NSDictionary *FCPeripheralInfo(FitCloudPeripheral *fp) {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    NSString *name = fp.peripheral.name;
    if (name.length == 0) {
        id advName = fp.advertisementData[CBAdvertisementDataLocalNameKey];
        name = [advName isKindOfClass:[NSString class]] ? advName : @"Noma'lum soat";
    }
    d[@"name"] = name;
    d[@"uuid"] = fp.peripheral.identifier.UUIDString ?: @"";
    d[@"rssi"] = fp.RSSI ?: @(0);
    d[@"mac"] = fp.macAddr ?: @"";
    d[@"chip"] = FCChipName(fp.chipVendor);
    d[@"project"] = fp.mainProjNo ?: @"";
    d[@"paired"] = @(fp.paired);
    d[@"allowBT"] = @(fp.allowConnectWithBT);
    return d;
}

#pragma mark - SDK callback (barcha usullar ixtiyoriy)

@interface FCBridgeCallback : NSObject <FitCloudCallback>
@end

@implementation FCBridgeCallback

- (void)OnFindiPhoneEvent { FCPost(@"findPhone", nil); }

- (void)OnStopFindiPhoneEvent { FCPost(@"stopFindPhone", nil); }

- (void)OnTakePhotoCtrl { FCPost(@"takePhoto", nil); }

- (void)OnWakeUpCamera { FCPost(@"openCamera", nil); }

- (void)OnExitCamera { FCPost(@"closeCamera", nil); }

- (void)OnBraceletAlive { FCPost(@"alive", nil); }

- (void)OnSOS { FCPost(@"sos", nil); }

- (void)OnRealTimeHealthMeasuringData:(NSArray<FitCloudRealTimeHealthMeasuringResultObject *> *)records {
    NSMutableArray *items = [NSMutableArray array];
    for (FitCloudRealTimeHealthMeasuringResultObject *r in records) {
        [items addObject:@{
            @"time": r.moment ?: [NSDate date],
            @"hr": @(r.heartRate),
            @"spo2": @(r.bloodOxygen),
            @"sys": @(r.systolic),
            @"dia": @(r.diastolic),
        }];
    }
    FCPost(@"realtime", @{@"records": items});
}

- (void)onLogMessage:(NSString *)message
               level:(FITCLOUDKITLOGLEVEL)level
           subsystem:(NSString *)subsystem
            category:(NSString *)category {
    FCPost(@"log", @{@"message": message ?: @"", @"level": @(level)});
}

@end

static FCBridgeCallback *gCallback = nil;

#pragma mark - FCBridge

@implementation FCBridge

+ (void)start {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gCallback = [FCBridgeCallback new];
        FitCloudOption *option = [FitCloudOption defaultOption];
        option.debugMode = NO;
        option.logLevel = FITCLOUDKITLOGLEVEL_INFO;
        option.includeTimestampInLogs = NO;
        option.shouldAutoReconnectWhenAppLaunch = YES;
        option.autoSyncSystemTime = YES;
        option.autoSyncUserLanguage = NO;   // tilni foydalanuvchi o'zi tanlaydi
        option.secsScanTimeOut = 15;
        [FitCloudKit initWithOption:option callback:gCallback];
        [self observeSDKEvents];
    });
}

+ (NSString *)sdkVersion {
    return [FitCloudKit sdkVersion] ?: @"?";
}

+ (void)observe:(NSString *)name as:(NSString *)event {
    [[NSNotificationCenter defaultCenter] addObserverForName:name
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        NSMutableDictionary *info = [NSMutableDictionary dictionary];
        id object = note.object;
        if ([object isKindOfClass:[FitCloudPeripheral class]]) {
            info[@"device"] = FCPeripheralInfo((FitCloudPeripheral *)object);
        } else if ([object isKindOfClass:[CBPeripheral class]]) {
            CBPeripheral *p = (CBPeripheral *)object;
            info[@"name"] = p.name ?: @"";
            info[@"uuid"] = p.identifier.UUIDString ?: @"";
        } else if ([object isKindOfClass:[FitCloudBatteryInfoObject class]]) {
            FitCloudBatteryInfoObject *b = (FitCloudBatteryInfoObject *)object;
            info[@"percent"] = @(b.percent);
            info[@"charging"] = @(b.state == BATTERYSTATE_CHARGING);
        } else if ([object isKindOfClass:[NSError class]]) {
            NSError *e = (NSError *)object;
            info[@"error"] = e.localizedDescription ?: @"Xato";
            info[@"code"] = @(e.code);
        }
        NSDictionary *ui = note.userInfo;
        if ([ui isKindOfClass:[NSDictionary class]]) {
            id result = ui[@"result"];
            if ([result isKindOfClass:[NSNumber class]]) {
                info[@"result"] = result;
            }
            id error = ui[@"error"];
            if ([error isKindOfClass:[NSError class]]) {
                info[@"error"] = [(NSError *)error localizedDescription] ?: @"Xato";
                info[@"code"] = @([(NSError *)error code]);
            }
        }
        FCPost(event, info);
    }];
}

+ (void)observeSDKEvents {
    [self observe:FITCLOUDEVENT_CENTRALMANAGER_DIDUPDATESTATE_NOTIFY as:@"bluetoothState"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_DISCOVERED_NOTIFY as:@"discovered"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_DISCOVERED_UPDATED_NOTIFY as:@"discovered"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_SCANSTART_ERROR_NOTIFY as:@"scanError"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_SCANSTOP_NOTIFY as:@"scanStopped"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_CONNECTING_NOTIFY as:@"connecting"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_CONNECTED_NOTIFY as:@"connected"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_CONNECT_FAILURE_NOTIFY as:@"connectFailed"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_DISCONNECT_NOTIFY as:@"disconnected"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_WRITECHARACTERISTIC_READY_NOTIFIY as:@"writeReady"];
    [self observe:FITCLOUDEVENT_BINDUSEROBJECT_BEGIN_NOTIFY as:@"bindBegin"];
    [self observe:FITCLOUDEVENT_BINDUSEROBJECT_RESULT_NOTIFY as:@"bindResult"];
    [self observe:FITCLOUDEVENT_UNBINDUSEROBJECT_RESULT_NOTIFY as:@"unbindResult"];
    [self observe:FITCLOUDEVENT_LOGINUSEROBJECT_RESULT_NOTIFY as:@"loginResult"];
    [self observe:FITCLOUDEVENT_INITIALIZE_RESULT_NOTIFY as:@"initResult"];
    [self observe:FITCLOUDEVENT_PREPARESYNCWORK_BEGIN_NOTIFY as:@"preparing"];
    [self observe:FITCLOUDEVENT_PREPARESYNCWORK_END_NOTIFY as:@"ready"];
    [self observe:FITCLOUDEVENT_BATTERYINFO_NOTIFY as:@"battery"];
    [self observe:FITCLOUDEVENT_LOW_BATTERY_ALERT_NOTIFY as:@"lowBattery"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_ALREADYUNBUND_OR_BIND_BY_OTHERCLIENT_NOTIFY as:@"kickedOut"];
    [self observe:FITCLOUDEVENT_WATCH_PAIRINGINFO_NOTMATCH_OR_MISSING_NOTIFY as:@"pairingMismatch"];
    [self observe:FITCLOUDEVENT_PERIPHERAL_REBOOT_RECOMMENDED_NOTIFY as:@"rebootRecommended"];
    [self observe:FITCLOUDEVENT_ALARMLIST_CHANGED_NOTIFY as:@"alarmsChanged"];
    [self observe:FITCLOUDEVENT_WATCHFACE_TOGGLED_NOTIFY as:@"watchfaceChanged"];
    [self observe:FITCLOUDEVENT_WATCHSIDE_PERFORM_STOP_FIND_WATCH_ACTION_NOTIFY as:@"findWatchStopped"];
    [self observe:FITCLOUDEVENT_WATCHSIDE_HEARTRATE_MEASURE_RESULT_NOTIFY as:@"watchMeasured"];
    [self observe:FITCLOUDEVENT_WATCHSIDE_WORKOUT_END_NOTIFY as:@"workoutEnded"];
    [self observe:FITCLOUDEVENT_WATCHCONFIG_REMOTE_MANUAL_CHANGED_NOTIFY as:@"configChanged"];
}

#pragma mark Qidirish / ulanish

+ (void)startScan { [FitCloudKit startScan]; }

+ (void)stopScan { [FitCloudKit stopScan]; }

+ (BOOL)connectDeviceWithUUID:(NSString *)uuid {
    for (FitCloudPeripheral *fp in [FitCloudKit discoveredDevices]) {
        if ([fp.peripheral.identifier.UUIDString isEqualToString:uuid]) {
            [FitCloudKit connect:fp.peripheral withClassicBT:fp.allowConnectWithBT];
            return YES;
        }
    }
    return NO;
}

+ (void)bindUser:(NSString *)userId force:(BOOL)force completion:(FCDoneBlock)completion {
    [FitCloudKit bindUserObject:userId randomCode:nil abortIfExist:!force block:FCWrap(completion)];
}

+ (void)unbindWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit unbindUserObject:YES block:FCWrap(completion)];
}

+ (void)ignoreConnectedDevice { [FitCloudKit ignoreConnectedDevice:YES]; }

+ (void)disconnect { [FitCloudKit disconnect]; }

+ (BOOL)reconnectLastDevice {
    FitCloudKitConnectRecord *last = [FitCloudKit lastConnectPeripheral];
    if (!last || last.isAlreadyUnbind) {
        return NO;
    }
    [FitCloudKit tryReconnect:last];
    return YES;
}

+ (void)showBluetoothPowerAlert { [FitCloudKit showBluetoothPowerAlertIfPossible]; }

#pragma mark Holat

+ (BOOL)isConnected { return [FitCloudKit isConnected]; }
+ (BOOL)isConnecting { return [FitCloudKit isConnecting]; }
+ (BOOL)isReady { return [FitCloudKit isDevicePrepareWorkFinished]; }
+ (BOOL)isBound { return [FitCloudKit alreadyBound]; }
+ (NSInteger)bindStatus { return (NSInteger)[FitCloudKit userBindStatus]; }
+ (NSInteger)bluetoothState { return (NSInteger)[FitCloudKit bleState]; }
+ (BOOL)isBluetoothPoweredOn { return [FitCloudKit bleState] == FITCLOUDBLECENTRALSTATE_POWEREDON; }

+ (NSDictionary<NSString *, id> *)lastDevice {
    FitCloudKitConnectRecord *last = [FitCloudKit lastConnectPeripheral];
    if (!last) {
        return nil;
    }
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"name"] = last.name ?: @"Soat";
    d[@"mac"] = last.macAddr ?: @"";
    d[@"uuid"] = last.uuid.UUIDString ?: @"";
    d[@"chip"] = last.chipVendor ? FCChipName((FITCLOUDCHIPVENDOR)last.chipVendor.integerValue) : @"Noma'lum";
    d[@"project"] = last.formatedProjNo ?: @"";
    d[@"firmware"] = last.formatedFirmwareVersion ?: @"";
    d[@"unbound"] = @(last.isAlreadyUnbind);
    return d;
}

#pragma mark Qurilma ma'lumotlari

+ (NSString *)chipVendorName {
    return FCChipName([FitCloudKit chipVendor]);
}

+ (NSArray<NSArray<NSString *> *> *)deviceInfoRows {
    NSMutableArray *rows = [NSMutableArray array];
    FitCloudKitConnectRecord *last = [FitCloudKit lastConnectPeripheral];
    FitCloudFirmwareVersionObject *fw = [FitCloudKit allConfig].firmware;
    [rows addObject:@[@"Nomi", last.name ?: @"—"]];
    [rows addObject:@[@"MAC manzil", [FitCloudKit macAddr] ?: (last.macAddr ?: @"—")]];
    [rows addObject:@[@"Chip", FCChipName([FitCloudKit chipVendor])]];
    [rows addObject:@[@"Platforma", FCSoCName([FitCloudKit socPlatformSeries])]];
    [rows addObject:@[@"Proshivka", [FitCloudKit firmwareFullVersion] ?: @"—"]];
    [rows addObject:@[@"Qisqa versiya", [FitCloudKit firmwareShortVersion] ?: @"—"]];
    if (fw) {
        [rows addObject:@[@"Loyiha raqami", fw.projectNo ?: @"—"]];
        [rows addObject:@[@"Proshivka (ichki)", fw.firmwareVersion ?: @"—"]];
        [rows addObject:@[@"Flash versiya", fw.flashVersion ?: @"—"]];
        [rows addObject:@[@"Patch versiya", fw.patchVersion ?: @"—"]];
    }
    if (last.uiVersion.length > 0) {
        [rows addObject:@[@"UI versiya", last.uiVersion]];
    }
    if (last.screenResolution) {
        CGSize size = [last.screenResolution CGSizeValue];
        [rows addObject:@[@"Ekran", [NSString stringWithFormat:@"%.0f × %.0f", size.width, size.height]]];
    }
    [rows addObject:@[@"SDK versiyasi", [FitCloudKit sdkVersion] ?: @"—"]];
    return rows;
}

+ (NSArray<NSString *> *)hardwareFeatureNames {
    FITCLOUDHARDWARE hw = [FitCloudKit allConfig].firmware.hardwareSupported;
    NSArray *table = @[
        @[@(FITCLOUDHARDWARE_HEARTRATE), @"Puls (yurak urishi)"],
        @[@(FITCLOUDHARDWARE_BLOODOXYGEN), @"Qondagi kislorod (SpO2)"],
        @[@(FITCLOUDHARDWARE_BLOODPRESSURE), @"Qon bosimi"],
        @[@(FITCLOUDHARDWARE_RESPIRATORYRATE), @"Nafas olish tezligi"],
        @[@(FITCLOUDHARDWARE_WEATHER), @"Ob-havo"],
        @[@(FITCLOUDHARDWARE_ECG), @"EKG"],
        @[@(FITCLOUDHARDWARE_SPORTSMODE), @"Sport rejimlari"],
        @[@(FITCLOUDHARDWARE_BODYTEMPERATURE), @"Tana harorati"],
        @[@(FITCLOUDHARDWARE_WOMENHEALTH), @"Ayollar salomatligi"],
        @[@(FITCLOUDHARDWARE_VOICERECOG), @"Ovozli boshqaruv"],
        @[@(FITCLOUDHARDWARE_STRESSINDEX), @"Stress indeksi"],
        @[@(FITCLOUDHARDWARE_GAMERECORDS), @"O'yinlar"],
        @[@(FITCLOUDHARDWARE_SCREENANDVIBRATEPARAM), @"Ekran va tebranish sozlamalari"],
        @[@(FITCLOUDHARDWARE_GPS), @"GPS moduli"],
        @[@(FITCLOUDHARDWARE_WATCHSPORTSWITHGPSCONNECT), @"Telefon GPS'i bilan sport"],
        @[@(FITCLOUDHARDWARE_ALLOWSYNCWATCHMANUALMEASUREDATA), @"Soatda qo'lda o'lchovlarni sinxronlash"],
        @[@(FITCLOUDHARDWARE_SPORTSMODEDIY), @"Sport rejimlarini yuklash"],
        @[@(FITCLOUDHARDWARE_SHOULDDISABLEDIYWATCHFACE), @"(Maxsus siferblat o'chirilgan)"],
        @[@(FITCLOUDHARDWARE_SHOULDDISABLESLEEPFEATURE), @"(Uyqu funksiyasi o'chirilgan)"],
        @[@(FITCLOUDHARDWARE_8762C), @"Realtek 8762C platformasi"],
        @[@(FITCLOUDHARDWARE_8773), @"Realtek 8773 platformasi"],
        @[@(FITCLOUDHARDWARE_568X), @"Bluetrum 568x platformasi"],
        @[@(FITCLOUDHARDWARE_NORDIC), @"Nordic chipi"],
    ];
    NSMutableArray *names = [NSMutableArray array];
    for (NSArray *row in table) {
        UInt32 bit = [row[0] unsignedIntValue];
        if ((hw & bit) == bit && bit != 0) {
            [names addObject:row[1]];
        }
    }
    return names;
}

+ (NSArray<NSDictionary<NSString *, id> *> *)firmwareFlags {
    FitCloudFirmwareVersionObject *fw = [FitCloudKit allConfig].firmware;
    if (!fw) {
        return @[];
    }
    NSMutableArray *flags = [NSMutableArray array];
    unsigned int count = 0;
    objc_property_t *props = class_copyPropertyList([FitCloudFirmwareVersionObject class], &count);
    for (unsigned int i = 0; i < count; i++) {
        const char *attrs = property_getAttributes(props[i]);
        // BOOL arm64 da "TB" (bool), eski holatlarda "Tc" (char) bo'lishi mumkin
        if (attrs && (strncmp(attrs, "TB", 2) == 0 || strncmp(attrs, "Tc", 2) == 0)) {
            NSString *name = [NSString stringWithUTF8String:property_getName(props[i])];
            id value = nil;
            @try {
                value = [fw valueForKey:name];
            } @catch (NSException *e) {
                value = nil;
            }
            if ([value isKindOfClass:[NSNumber class]]) {
                [flags addObject:@{@"name": name, @"value": @([value boolValue])}];
            }
        }
    }
    free(props);
    [flags sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] compare:b[@"name"]];
    }];
    return flags;
}

+ (BOOL)firmwareFlag:(NSString *)name {
    FitCloudFirmwareVersionObject *fw = [FitCloudKit allConfig].firmware;
    if (!fw) {
        return NO;
    }
    @try {
        id value = [fw valueForKey:name];
        return [value isKindOfClass:[NSNumber class]] ? [value boolValue] : NO;
    } @catch (NSException *e) {
        return NO;
    }
}

+ (BOOL)hasHardwareFeature:(NSString *)key {
    FITCLOUDHARDWARE hw = [FitCloudKit allConfig].firmware.hardwareSupported;
    NSDictionary<NSString *, NSNumber *> *map = @{
        @"heartRate": @(FITCLOUDHARDWARE_HEARTRATE),
        @"spo2": @(FITCLOUDHARDWARE_BLOODOXYGEN),
        @"bloodPressure": @(FITCLOUDHARDWARE_BLOODPRESSURE),
        @"respiratoryRate": @(FITCLOUDHARDWARE_RESPIRATORYRATE),
        @"weather": @(FITCLOUDHARDWARE_WEATHER),
        @"ecg": @(FITCLOUDHARDWARE_ECG),
        @"sportsMode": @(FITCLOUDHARDWARE_SPORTSMODE),
        @"temperature": @(FITCLOUDHARDWARE_BODYTEMPERATURE),
        @"womenHealth": @(FITCLOUDHARDWARE_WOMENHEALTH),
        @"stress": @(FITCLOUDHARDWARE_STRESSINDEX),
        @"gps": @(FITCLOUDHARDWARE_GPS),
        @"screenVibrate": @(FITCLOUDHARDWARE_SCREENANDVIBRATEPARAM),
    };
    NSNumber *bit = map[key];
    if (!bit) {
        return NO;
    }
    return (hw & bit.unsignedIntValue) != 0;
}

#pragma mark Batareya va bugun

+ (void)fetchBatteryWithCompletion:(void (^)(BOOL, NSInteger, BOOL))completion {
    [FitCloudKit getBatteryInfoWithBlock:^(BOOL succeed, FitCloudBatteryInfoObject *batteryInfo, NSError *error) {
        FCMain(^{
            completion(succeed && batteryInfo != nil,
                       batteryInfo ? (NSInteger)batteryInfo.percent : 0,
                       batteryInfo ? batteryInfo.state == BATTERYSTATE_CHARGING : NO);
        });
    }];
}

+ (void)fetchTodayWithCompletion:(void (^)(BOOL, NSDictionary<NSString *, NSNumber *> *))completion {
    [FitCloudKit requestHealthAndSportsDataTodayWithBlock:^(BOOL succeed, NSString *userId, FitCloudDailyHealthAndSportsDataObject *d, NSError *error) {
        NSDictionary *data = nil;
        if (succeed && d) {
            data = @{
                @"steps": @(d.steps),
                @"distanceMeters": @(d.distance),
                @"kcal": @((double)d.calorie / 1000.0),
                @"deepSleepMin": @(d.deepSleepInMinutes),
                @"lightSleepMin": @(d.lightSleepInMinutes),
                @"avgBPM": @(d.avgBPM),
                @"activeMin": @(d.durationInMinutes),
            };
        }
        FCMain(^{ completion(data != nil, data); });
    }];
}

+ (void)fetchLatestMeasurementsWithCompletion:(void (^)(BOOL, NSDictionary<NSString *, NSNumber *> *))completion {
    if (![self firmwareFlag:@"allowRetrieveLatestMeasurementData"]) {
        completion(NO, nil);
        return;
    }
    [FitCloudKit requestLatestHealthMeasurementDataWithBlock:^(BOOL succeed, FitCloudLatestHealthMeasurementDataObject *d, NSError *error) {
        NSDictionary *data = nil;
        if (succeed && d) {
            data = @{
                @"hr": @(d.bpm),
                @"spo2": @(d.SpO2),
                @"sys": @(d.systolic),
                @"dia": @(d.diastolic),
                @"stress": @(d.stressIndex),
            };
        }
        FCMain(^{ completion(data != nil, data); });
    }];
}

#pragma mark Tarix

+ (void)addSample:(NSMutableArray *)out kind:(NSString *)kind time:(NSDate *)time value:(double)value value2:(NSNumber *_Nullable)value2 {
    if (!time) {
        return;
    }
    NSMutableDictionary *s = [NSMutableDictionary dictionaryWithDictionary:@{@"kind": kind, @"time": time, @"value": @(value)}];
    if (value2) {
        s[@"value2"] = value2;
    }
    [out addObject:s];
}

+ (NSArray *)flattenRecords:(NSArray *)records {
    NSMutableArray *out = [NSMutableArray array];
    for (id record in records) {
        if ([record isKindOfClass:[FitCloudStepRecordObject class]]) {
            FitCloudStepRecordObject *r = record;
            for (FitCloudStepItemObject *it in r.items) {
                [self addSample:out kind:@"steps" time:it.moment value:it.steps value2:nil];
                if (it.distance) {
                    [self addSample:out kind:@"distance" time:it.moment value:it.distance.doubleValue / 100.0 value2:nil];
                }
                if (it.calorie) {
                    [self addSample:out kind:@"calories" time:it.moment value:it.calorie.doubleValue / 1000.0 value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudSleepRecordObject class]]) {
            // SDK hujjatiga ko'ra: har bir bo'lak oldingi lahzadan (birinchisi uchun
            // yozuv boshidan) shu bo'lak lahzasigacha davom etadi, sifati — shu bo'lakniki.
            FitCloudSleepRecordObject *r = record;
            NSDate *previous = r.begin;
            for (FitCloudSleepItemObject *it in r.items) {
                if (!it.moment) {
                    continue;
                }
                NSTimeInterval seconds = previous ? [it.moment timeIntervalSinceDate:previous] : r.interval;
                if (seconds <= 0 || seconds > 4 * 3600) {
                    seconds = r.interval > 0 ? r.interval : 300;
                }
                [self addSample:out kind:@"sleep" time:it.moment value:(double)it.quality value2:@(seconds)];
                previous = it.moment;
            }
            if (r.sleepScore) {
                [self addSample:out kind:@"sleepScore" time:r.begin value:r.sleepScore.doubleValue value2:r.sleepEfficiency];
            }
        } else if ([record isKindOfClass:[FitCloudHRRecordObject class]]) {
            FitCloudHRRecordObject *r = record;
            for (FitCloudHRItemObject *it in r.items) {
                if (it.value > 0) {
                    [self addSample:out kind:@"hr" time:it.moment value:it.value value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudBORecordObject class]]) {
            FitCloudBORecordObject *r = record;
            for (FitCloudBOItemObject *it in r.items) {
                if (it.value > 0) {
                    [self addSample:out kind:@"spo2" time:it.moment value:it.value value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudBPRecordObject class]]) {
            FitCloudBPRecordObject *r = record;
            for (FitCloudBPItemObject *it in r.items) {
                if (it.systolic > 0) {
                    [self addSample:out kind:@"bp" time:it.moment value:it.systolic value2:@(it.diastolic)];
                }
            }
        } else if ([record isKindOfClass:[FitCloudBRRecordObject class]]) {
            FitCloudBRRecordObject *r = record;
            for (FitCloudBRItemObject *it in r.items) {
                if (it.value > 0) {
                    [self addSample:out kind:@"breath" time:it.moment value:it.value value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudBTRecordObject class]]) {
            FitCloudBTRecordObject *r = record;
            for (FitCloudBTItemObject *it in r.items) {
                double t = it.body > 0 ? it.body : it.wrist;
                if (t > 0) {
                    [self addSample:out kind:@"temp" time:it.moment value:t value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudStressIndexRecordObject class]]) {
            FitCloudStressIndexRecordObject *r = record;
            for (FitCloudStressIndexItemObject *it in r.items) {
                if (it.stressIndex > 0) {
                    [self addSample:out kind:@"stress" time:it.moment value:it.stressIndex value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudHRVRecordObject class]]) {
            FitCloudHRVRecordObject *r = record;
            for (FitCloudHRVItemObject *it in r.items) {
                if (it.value > 0) {
                    [self addSample:out kind:@"hrv" time:it.moment value:it.value value2:nil];
                }
            }
        } else if ([record isKindOfClass:[FitCloudSleepScoreRecordObject class]]) {
            FitCloudSleepScoreRecordObject *r = record;
            for (FitCloudSleepScoreItemObject *it in r.items) {
                [self addSample:out kind:@"sleepScore" time:it.moment value:it.score value2:@(it.efficiency)];
            }
        } else if ([record isKindOfClass:[FitCloudSportsRecordObject class]]) {
            FitCloudSportsRecordObject *r = record;
            NSInteger steps = 0, meters = 0, cal = 0;
            for (FitCloudSportsItemObject *it in r.items) {
                steps += it.steps;
                meters += it.distance;
                cal += it.calorie;
            }
            NSDate *end = r.items.lastObject.moment ?: r.begin;
            NSTimeInterval duration = MAX(0, [end timeIntervalSinceDate:r.begin]);
            double hrSum = 0;
            NSInteger hrCount = 0;
            for (FitCloudBPMDataModel *b in r.bpmDataArray) {
                if (b.value.doubleValue > 0) {
                    hrSum += b.value.doubleValue;
                    hrCount += 1;
                }
            }
            NSMutableDictionary *w = [NSMutableDictionary dictionary];
            w[@"kind"] = @"workout";
            w[@"time"] = r.begin ?: [NSDate date];
            w[@"value"] = r.workoutType ?: @(0);
            w[@"value2"] = @(duration);
            w[@"steps"] = @(steps);
            w[@"meters"] = @(meters);
            w[@"kcal"] = @((double)cal / 1000.0);
            if (hrCount > 0) {
                w[@"avgHR"] = @(hrSum / hrCount);
            }
            [out addObject:w];
        }
    }
    return out;
}

+ (void)syncHistoryWithProgress:(void (^)(CGFloat))progress
                     completion:(void (^)(BOOL, NSArray<NSDictionary<NSString *, id> *> *, NSError *))completion {
    if (![FitCloudKit canSyncDataNow]) {
        NSError *err = [NSError errorWithDomain:@"Soatim" code:1
                                       userInfo:@{NSLocalizedDescriptionKey: @"Soat hozir band yoki ulanmagan. Birozdan so'ng urinib ko'ring."}];
        completion(NO, @[], err);
        return;
    }
    __block NSMutableArray *all = [NSMutableArray array];
    __block BOOL okAll = NO;
    __block NSError *lastError = nil;
    [FitCloudKit manualSyncDataWithOption:FITCLOUDDATASYNCOPTION_ALL
                                 progress:^(CGFloat p, NSString *tip) {
        if (progress) {
            FCMain(^{ progress(p); });
        }
    } block:^(BOOL succeed, NSString *userId, NSArray<FitCloudManualSyncRecordObject *> *records, NSError *error) {
        okAll = succeed;
        lastError = error;
        if (records.count > 0) {
            [all addObjectsFromArray:[self flattenRecords:records]];
        }
    } finished:^{
        FCMain(^{ completion(okAll || all.count > 0, all, lastError); });
    }];
}

#pragma mark Bildirishnomalar

+ (NSArray<NSArray *> *)allNotificationApps {
    return @[
        @[FitCloudNotificationAppCall, @"Qo'ng'iroqlar"],
        @[FitCloudNotificationAppSMS, @"SMS / iMessage"],
        @[FitCloudNotificationAppTelegram, @"Telegram"],
        @[FitCloudNotificationAppWhatsApp, @"WhatsApp"],
        @[FitCloudNotificationAppWhatsAppBusiness, @"WhatsApp Business"],
        @[FitCloudNotificationAppInstagram, @"Instagram"],
        @[FitCloudNotificationAppFacebook, @"Facebook"],
        @[FitCloudNotificationAppMessenger, @"Messenger"],
        @[FitCloudNotificationAppYouTube, @"YouTube"],
        @[FitCloudNotificationAppTikTok, @"TikTok"],
        @[FitCloudNotificationAppTwitter, @"X (Twitter)"],
        @[FitCloudNotificationAppSnapchat, @"Snapchat"],
        @[FitCloudNotificationAppViber, @"Viber"],
        @[FitCloudNotificationAppSkype, @"Skype"],
        @[FitCloudNotificationAppZoom, @"Zoom"],
        @[FitCloudNotificationAppTeams, @"Microsoft Teams"],
        @[FitCloudNotificationAppMail, @"Pochta (Mail)"],
        @[FitCloudNotificationAppGmail, @"Gmail"],
        @[FitCloudNotificationAppOutlook, @"Outlook"],
        @[FitCloudNotificationAppCalendar, @"Kalendar"],
        @[FitCloudNotificationAppLinkedIn, @"LinkedIn"],
        @[FitCloudNotificationAppPinterest, @"Pinterest"],
        @[FitCloudNotificationAppLINE, @"LINE"],
        @[FitCloudNotificationAppKakao, @"KakaoTalk"],
        @[FitCloudNotificationAppWeChat, @"WeChat"],
        @[FitCloudNotificationAppQQ, @"QQ"],
        @[FitCloudNotificationAppVK, @"VK (ВКонтакте)"],
        @[FitCloudNotificationAppMax, @"MAX"],
        @[FitCloudNotificationAppYandexGo, @"Yandex Go"],
        @[FitCloudNotificationAppYandexMaps, @"Yandex Maps"],
        @[FitCloudNotificationAppYandexMarket, @"Yandex Market"],
        @[FitCloudNotificationAppWildberries, @"Wildberries"],
        @[FitCloudNotificationAppOzon, @"Ozon"],
        @[FitCloudNotificationAppUber, @"Uber"],
        @[FitCloudNotificationAppAmazon, @"Amazon"],
        @[FitCloudNotificationAppAppleMusic, @"Apple Music"],
        @[FitCloudNotificationAppGooglePlay, @"Google Play"],
        @[FitCloudNotificationAppGoogleDrive, @"Google Drive"],
        @[FitCloudNotificationAppOther, @"Boshqa ilovalar"],
    ];
}

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)notificationAppCatalog {
    NSMutableArray *result = [NSMutableArray array];
    for (NSArray *pair in [self allNotificationApps]) {
        NSString *appId = pair[0];
        if ([FitCloudKit isDeviceSupportNotificationApp:appId]) {
            [result addObject:@{@"id": appId, @"name": pair[1]}];
        }
    }
    return result;
}

+ (void)fetchEnabledNotificationAppsWithCompletion:(void (^)(BOOL, NSArray<NSString *> *))completion {
    [FitCloudKit getEnabledNotificationAppsWithCompletion:^(BOOL succeed, NSSet<FitCloudNotificationApp> *apps, NSError *error) {
        NSArray *list = apps ? [apps allObjects] : nil;
        FCMain(^{ completion(succeed, list); });
    }];
}

+ (void)setEnabledNotificationApps:(NSArray<NSString *> *)appIds completion:(FCDoneBlock)completion {
    NSSet<FitCloudNotificationApp> *set = [NSSet setWithArray:appIds];
    [FitCloudKit setEnabledNotificationApps:set completion:FCWrap(completion)];
}

#pragma mark Vaqt, til, ob-havo, afzalliklar

+ (void)syncTimeWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit syncSystemTimeWithCompletion:FCWrap(completion)];
}

+ (void)fetchSupportedLanguagesWithCompletion:(void (^)(NSArray<NSNumber *> *))completion {
    if (![self firmwareFlag:@"allowQueryWatchSupportedLanguages"]) {
        completion(@[]);
        return;
    }
    [FitCloudKit queryWatchSupportedLanguagesWithCompletion:^(BOOL success, NSArray<NSNumber *> *languages, NSError *error) {
        NSArray *list = (success && languages) ? languages : @[];
        FCMain(^{ completion(list); });
    }];
}

+ (void)fetchLanguageWithCompletion:(void (^)(NSInteger))completion {
    if (![self firmwareFlag:@"allowQueryDeviceLanguage"]) {
        completion(-1);
        return;
    }
    [FitCloudKit queryWatchLanguageWithCompletion:^(BOOL success, FITCLOUDLANGUAGE lang, NSError *error) {
        FCMain(^{ completion(success ? (NSInteger)lang : -1); });
    }];
}

+ (void)setLanguage:(NSInteger)code completion:(FCDoneBlock)completion {
    [FitCloudKit syncSpecificLanguageToWatch:(FITCLOUDLANGUAGE)code
                                  completion:^(BOOL success, NSError *error) {
        if (completion) {
            FCMain(^{ completion(success, error); });
        }
    }];
}

static NSInteger FCInt(NSDictionary *d, NSString *key, NSInteger fallback) {
    id v = d[key];
    return [v isKindOfClass:[NSNumber class]] ? [v integerValue] : fallback;
}

static SInt8 FCClampTemp(NSInteger t) {
    return (SInt8)MAX(-127, MIN(127, t));
}

+ (void)sendWeather:(NSDictionary<NSString *, id> *)weather completion:(FCDoneBlock)completion {
    FitCloudWeatherObject *w = [FitCloudWeatherObject new];
    w.temperature = FCClampTemp(FCInt(weather, @"temp", 0));
    w.min = FCClampTemp(FCInt(weather, @"min", 0));
    w.max = FCClampTemp(FCInt(weather, @"max", 0));
    w.weatherType = (Byte)FCInt(weather, @"type", FITCLOUDWEATHERTYPE_UNKNOWN);
    NSString *city = weather[@"city"];
    w.city = [city isKindOfClass:[NSString class]] ? city : @"";
    w.updateDate = [NSDate date];
    w.humidity = (UInt8)MAX(0, MIN(100, FCInt(weather, @"humidity", 0)));
    w.uvIndex = (UInt8)MAX(0, MIN(15, FCInt(weather, @"uv", 0)));
    w.pressure = (UInt32)MAX(0, FCInt(weather, @"pressure", 0));
    w.windScale = (UInt8)MAX(0, MIN(17, FCInt(weather, @"windScale", 0)));
    w.visibility = (UInt16)MAX(0, MIN(30000, FCInt(weather, @"visibility", 10000)));
    w.airQualityIndex = (UInt16)MAX(0, MIN(400, FCInt(weather, @"aqi", 0)));
    NSArray *forecastIn = weather[@"forecast"];
    NSMutableArray *forecast = [NSMutableArray array];
    if ([forecastIn isKindOfClass:[NSArray class]]) {
        for (NSDictionary *day in forecastIn) {
            if (![day isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            FitCloudWeatherForecast *f = [FitCloudWeatherForecast new];
            f.min = FCClampTemp(FCInt(day, @"min", 0));
            f.max = FCClampTemp(FCInt(day, @"max", 0));
            f.weatherType = (Byte)FCInt(day, @"type", FITCLOUDWEATHERTYPE_UNKNOWN);
            [forecast addObject:f];
            if (forecast.count >= 14) {
                break;
            }
        }
    }
    w.forecast = forecast;
    [FitCloudKit syncWeather:w completion:FCWrap(completion)];
}

+ (void)fetchPreferencesWithCompletion:(void (^)(BOOL, NSDictionary<NSString *, NSNumber *> *))completion {
    [FitCloudKit getFitCloudPreferWithBlock:^(BOOL succeed, FITCLOUDPREFER prefer, NSError *error) {
        NSDictionary *d = nil;
        if (succeed) {
            d = @{
                @"rightHand": @((prefer & FITCLOUDPREFER_RIGHTHAND) != 0),
                @"enhancedDetection": @((prefer & FITCLOUDPREFER_ENHANCEDDETECTION) != 0),
                @"show12Hours": @((prefer & FITCLOUDPREFER_SHOWAS12HOURS) != 0),
                @"imperial": @((prefer & FITCLOUDPREFER_IMPERIALUNIT) != 0),
                @"fahrenheit": @((prefer & FITCLOUDPREFER_FAHRENHEIT) != 0),
                @"weatherPush": @((prefer & FITCLOUDPREFER_WEATHERPUSH) != 0),
                @"vibrateOnDisconnect": @((prefer & FITCLOUDPREFER_VIBRATEWHENDISCONNECT) != 0),
            };
        }
        FCMain(^{ completion(succeed, d); });
    }];
}

+ (void)setPreferences:(NSDictionary<NSString *, NSNumber *> *)prefs completion:(FCDoneBlock)completion {
    FITCLOUDPREFER p = FITCLOUDPREFER_NONE;
    if ([prefs[@"rightHand"] boolValue]) p |= FITCLOUDPREFER_RIGHTHAND;
    if ([prefs[@"enhancedDetection"] boolValue]) p |= FITCLOUDPREFER_ENHANCEDDETECTION;
    if ([prefs[@"show12Hours"] boolValue]) p |= FITCLOUDPREFER_SHOWAS12HOURS;
    if ([prefs[@"imperial"] boolValue]) p |= FITCLOUDPREFER_IMPERIALUNIT;
    if ([prefs[@"fahrenheit"] boolValue]) p |= FITCLOUDPREFER_FAHRENHEIT;
    if ([prefs[@"weatherPush"] boolValue]) p |= FITCLOUDPREFER_WEATHERPUSH;
    if ([prefs[@"vibrateOnDisconnect"] boolValue]) p |= FITCLOUDPREFER_VIBRATEWHENDISCONNECT;
    [FitCloudKit setFitCloudPrefer:p block:FCWrap(completion)];
}

#pragma mark Budilniklar

+ (void)fetchAlarmsWithCompletion:(void (^)(BOOL, NSArray<NSDictionary<NSString *, id> *> *))completion {
    [FitCloudKit fetchAlarmClockWithCompletion:^(BOOL success, NSArray<FitCloudAlarmObject *> *alarmClockArray, NSError *error) {
        NSMutableArray *list = [NSMutableArray array];
        for (FitCloudAlarmObject *a in alarmClockArray) {
            NSInteger hour = a.fire.hour == NSDateComponentUndefined ? 0 : a.fire.hour;
            NSInteger minute = a.fire.minute == NSDateComponentUndefined ? 0 : a.fire.minute;
            [list addObject:@{
                @"id": @(a.alarmId),
                @"hour": @(hour),
                @"minute": @(minute),
                @"cycle": @((NSInteger)a.cycle),
                @"label": a.label ?: @"",
                @"on": @(a.on),
            }];
        }
        FCMain(^{ completion(success, list); });
    }];
}

+ (void)sendAlarms:(NSArray<NSDictionary<NSString *, id> *> *)alarms completion:(FCDoneBlock)completion {
    NSMutableArray<FitCloudAlarmObject *> *objects = [NSMutableArray array];
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDate *now = [NSDate date];
    NSInteger index = 0;
    for (NSDictionary *d in alarms) {
        FitCloudAlarmObject *a = [FitCloudAlarmObject new];
        a.alarmId = index;
        NSInteger hour = FCInt(d, @"hour", 7);
        NSInteger minute = FCInt(d, @"minute", 0);
        NSInteger cycle = FCInt(d, @"cycle", 0);
        NSDateComponents *fire = [NSDateComponents new];
        // Bir martalik budilnik uchun aniq sana kerak: bugun yoki ertaga.
        NSDateComponents *today = [cal components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute)
                                         fromDate:now];
        NSDate *base = now;
        if (cycle == 0 && (hour < today.hour || (hour == today.hour && minute <= today.minute))) {
            base = [cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:now options:0];
        }
        NSDateComponents *day = [cal components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:base];
        fire.year = day.year;
        fire.month = day.month;
        fire.day = day.day;
        fire.hour = hour;
        fire.minute = minute;
        a.fire = fire;
        a.cycle = (FITCLOUDALARMCYCLE)cycle;
        NSString *label = d[@"label"];
        a.label = [label isKindOfClass:[NSString class]] ? label : @"";
        a.on = [d[@"on"] boolValue];
        [objects addObject:a];
        index += 1;
        if (index >= 8) {
            break; // soat ko'pi bilan 8 ta budilnikni qabul qiladi
        }
    }
    [FitCloudKit sendAlarmClockArray:objects completion:FCWrap(completion)];
}

#pragma mark Eslatmalar

+ (void)fetchReminder:(NSString *)kind completion:(void (^)(BOOL, NSDictionary<NSString *, NSNumber *> *))completion {
    void (^finish)(BOOL, NSDictionary *) = ^(BOOL ok, NSDictionary *values) {
        FCMain(^{ completion(ok, values); });
    };
    if ([kind isEqualToString:@"sedentary"]) {
        [FitCloudKit getSedentaryRemindSettingWithBlock:^(BOOL succeed, FitCloudLSRObject *s, NSError *error) {
            finish(succeed && s, s ? @{@"on": @(s.on), @"begin": @(s.begin), @"end": @(s.end),
                                       @"interval": @(s.interval), @"lunchOff": @(s.offWhenLunchBreak)} : nil);
        }];
    } else if ([kind isEqualToString:@"drink"]) {
        [FitCloudKit getDrinkRemindSettingWithBlock:^(BOOL succeed, FitCloudDRObject *s, NSError *error) {
            finish(succeed && s, s ? @{@"on": @(s.on), @"begin": @(s.begin), @"end": @(s.end),
                                       @"interval": @(s.interval)} : nil);
        }];
    } else if ([kind isEqualToString:@"wristWake"]) {
        [FitCloudKit getWristWakeUpSettingWithBlock:^(BOOL succeed, FitCloudWWUObject *s, NSError *error) {
            finish(succeed && s, s ? @{@"on": @(s.on), @"begin": @(s.begin), @"end": @(s.end)} : nil);
        }];
    } else if ([kind isEqualToString:@"dnd"]) {
        [FitCloudKit getDNDSettingWithBlock:^(BOOL succeed, FitCloudDNDSetting *s, NSError *error) {
            finish(succeed && s, s ? @{@"on": @(s.on), @"periodOn": @(s.dndPeriodOn),
                                       @"begin": @(s.periodBegin), @"end": @(s.periodEnd)} : nil);
        }];
    } else if ([kind isEqualToString:@"healthMonitor"]) {
        [FitCloudKit getHealthTimingMonitorSettingWithBlock:^(BOOL succeed, FitCloudHTMObject *s, NSError *error) {
            finish(succeed && s, s ? @{@"on": @(s.on), @"begin": @(s.begin), @"end": @(s.end),
                                       @"interval": @(s.interval)} : nil);
        }];
    } else {
        finish(NO, nil);
    }
}

+ (void)setReminder:(NSString *)kind values:(NSDictionary<NSString *, NSNumber *> *)v completion:(FCDoneBlock)completion {
    BOOL on = [v[@"on"] boolValue];
    UInt16 begin = (UInt16)MAX(0, MIN(1439, FCInt(v, @"begin", 480)));
    UInt16 end = (UInt16)MAX(0, MIN(1439, FCInt(v, @"end", 1320)));
    UInt16 interval = (UInt16)MAX(1, FCInt(v, @"interval", 60));
    if ([kind isEqualToString:@"sedentary"]) {
        FitCloudLSRObject *s = [FitCloudLSRObject new];
        s.on = on; s.begin = begin; s.end = end; s.interval = interval;
        s.offWhenLunchBreak = [v[@"lunchOff"] boolValue];
        [FitCloudKit setSedentaryRemind:s block:FCWrap(completion)];
    } else if ([kind isEqualToString:@"drink"]) {
        FitCloudDRObject *s = [FitCloudDRObject new];
        s.on = on; s.begin = begin; s.end = end; s.interval = interval;
        [FitCloudKit setDrinkRemind:s block:FCWrap(completion)];
    } else if ([kind isEqualToString:@"wristWake"]) {
        FitCloudWWUObject *s = [FitCloudWWUObject new];
        s.on = on; s.begin = begin; s.end = end;
        [FitCloudKit setWristWakeUp:s block:FCWrap(completion)];
    } else if ([kind isEqualToString:@"dnd"]) {
        FitCloudDNDSetting *s = [FitCloudDNDSetting new];
        s.on = on; s.dndPeriodOn = [v[@"periodOn"] boolValue];
        s.periodBegin = begin; s.periodEnd = end;
        [FitCloudKit setDND:s block:FCWrap(completion)];
    } else if ([kind isEqualToString:@"healthMonitor"]) {
        FitCloudHTMObject *s = [FitCloudHTMObject new];
        s.on = on; s.begin = begin; s.end = end; s.interval = interval;
        [FitCloudKit setHealthTimingMonitor:s block:FCWrap(completion)];
    } else if (completion) {
        completion(NO, nil);
    }
}

#pragma mark Ekran va tebranish

static NSInteger FCLevelValue(NSInteger level, NSInteger l1, NSInteger l2, NSInteger l3, NSInteger l4, NSInteger l5) {
    switch (level) {
        case 1: return l1;
        case 2: return l2;
        case 3: return l3;
        case 4: return l4;
        default: return l5;
    }
}

static NSArray<NSNumber *> *FCLevels(NSInteger count, NSArray<NSNumber *> *all) {
    NSInteger n = MAX(0, MIN(count, (NSInteger)all.count));
    return [all subarrayWithRange:NSMakeRange(0, n)];
}

+ (void)fetchScreenAndVibrationWithCompletion:(void (^)(BOOL, NSDictionary<NSString *, id> *))completion {
    [FitCloudKit getScreenAndVibrateSettingsWithBlock:^(BOOL succeed, FitCloudScreenSetting *screen, FitCloudVibrateSetting *vibrate, NSError *error) {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        FitCloudScreenBrightness *b = screen.screenBrightness;
        if (b) {
            d[@"brightness"] = @(b.currentBrightness);
            d[@"brightnessValues"] = FCLevels(b.brightnessSupportedLevelCount,
                                              @[@(b.brightnessForLevel1), @(b.brightnessForLevel2), @(b.brightnessForLevel3),
                                                @(b.brightnessForLevel4), @(b.brightnessForLevel5)]);
        }
        FitCloudBrightScreenDuration *s = screen.brightScreenDuration;
        if (s) {
            d[@"screenOn"] = @(s.currentDuration);
            d[@"screenOnValues"] = FCLevels(s.durationSupportedLevelCount,
                                            @[@(s.durationForLevel1), @(s.durationForLevel2), @(s.durationForLevel3),
                                              @(s.durationForLevel4), @(s.durationForLevel5)]);
        }
        if (vibrate) {
            d[@"vibration"] = @(vibrate.currentVibrate);
            d[@"vibrationValues"] = FCLevels(vibrate.vibrateSupportedLevelCount,
                                             @[@(vibrate.vibrateForLevel0), @(vibrate.vibrateForLevel1), @(vibrate.vibrateForLevel2),
                                               @(vibrate.vibrateForLevel3), @(vibrate.vibrateForLevel4)]);
        }
        FCMain(^{ completion(succeed && d.count > 0, d); });
    }];
}

+ (void)setScreenAndVibration:(NSDictionary<NSString *, NSNumber *> *)values completion:(FCDoneBlock)completion {
    [FitCloudKit getScreenAndVibrateSettingsWithBlock:^(BOOL succeed, FitCloudScreenSetting *screen, FitCloudVibrateSetting *vibrate, NSError *error) {
        if (!succeed || !screen || !vibrate) {
            if (completion) {
                FCMain(^{ completion(NO, error); });
            }
            return;
        }
        NSNumber *brightnessLevel = values[@"brightnessLevel"];
        if (brightnessLevel && screen.screenBrightness) {
            FitCloudScreenBrightness *b = screen.screenBrightness;
            b.currentBrightness = (UInt8)FCLevelValue(brightnessLevel.integerValue,
                                                      b.brightnessForLevel1, b.brightnessForLevel2,
                                                      b.brightnessForLevel3, b.brightnessForLevel4,
                                                      b.brightnessForLevel5);
        }
        NSNumber *screenLevel = values[@"screenOnLevel"];
        if (screenLevel && screen.brightScreenDuration) {
            FitCloudBrightScreenDuration *s = screen.brightScreenDuration;
            s.currentDuration = (UInt8)FCLevelValue(screenLevel.integerValue,
                                                    s.durationForLevel1, s.durationForLevel2,
                                                    s.durationForLevel3, s.durationForLevel4,
                                                    s.durationForLevel5);
        }
        NSNumber *vibrationLevel = values[@"vibrationLevel"];
        if (vibrationLevel) {
            switch (vibrationLevel.integerValue) {
                case 0: vibrate.currentVibrate = vibrate.vibrateForLevel0; break;
                case 1: vibrate.currentVibrate = vibrate.vibrateForLevel1; break;
                case 2: vibrate.currentVibrate = vibrate.vibrateForLevel2; break;
                case 3: vibrate.currentVibrate = vibrate.vibrateForLevel3; break;
                default: vibrate.currentVibrate = vibrate.vibrateForLevel4; break;
            }
        }
        [FitCloudKit setScreenSettings:screen vibrateSettings:vibrate completion:FCWrap(completion)];
    }];
}

#pragma mark Profil va maqsad

+ (void)setProfileMale:(BOOL)male age:(NSInteger)age heightCm:(double)height weightKg:(double)weight completion:(FCDoneBlock)completion {
    FitCloudUserProfileObject *p = [FitCloudUserProfileObject new];
    p.gender = male ? FITCLOUDGENDER_MALE : FITCLOUDGENDER_FEMALE;
    p.age = (UInt8)MAX(5, MIN(100, age));
    p.height = (float)height;
    p.weight = (float)weight;
    [FitCloudKit setUserProfile:p block:FCWrap(completion)];
}

+ (void)setGoalSteps:(NSInteger)steps distanceMeters:(NSInteger)meters kcal:(NSInteger)kcal minutes:(NSInteger)minutes completion:(FCDoneBlock)completion {
    [FitCloudKit setDailyGoalWithStepCount:(UInt32)MAX(0, steps)
                                  distance:(UInt32)MAX(0, meters * 100)
                                   calorie:(UInt32)MAX(0, kcal * 1000)
                                  duration:(UInt16)MAX(0, MIN(1440, minutes))
                                 timestamp:nil
                                     block:FCWrap(completion)];
}

#pragma mark Amallar

+ (void)findWatchWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit findWatchWithCompletion:FCWrap(completion)];
}

+ (void)stopFindWatchWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit stopFindWatchWithCompletion:FCWrap(completion)];
}

+ (void)notifyFindPhoneRingEnded {
    [FitCloudKit notifyAppFindiPhoneRingPlayEndWithBlock:nil];
}

+ (void)rebootWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit rebootWithBlock:FCWrap(completion)];
}

+ (void)powerOffWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit turnOffWithBlock:FCWrap(completion)];
}

+ (void)factoryResetWithCompletion:(FCDoneBlock)completion {
    [FitCloudKit restoreAsFactorySettingsWithBlock:FCWrap(completion)];
}

+ (void)notifyCameraOpen:(BOOL)open {
    [FitCloudKit notifyAppCameraState:(open ? APPCAMERASTATE_FOREGROUND : APPCAMERASTATE_BACKGROUND) withBlock:nil];
}

#pragma mark Real vaqt o'lchovi

+ (void)startRealtimeHeartRate:(BOOL)heartRate spo2:(BOOL)spo2 bloodPressure:(BOOL)bloodPressure completion:(FCDoneBlock)completion {
    FITCLOUDREALTIMEMHEALTHEASUREITEM item = FITCLOUDREALTIMEMHEALTHEASUREITEM_NONE;
    if (heartRate) item |= FITCLOUDREALTIMEMHEALTHEASUREITEM_HEARTRATE;
    if (spo2) item |= FITCLOUDREALTIMEMHEALTHEASUREITEM_BLOODOXYGEN;
    if (bloodPressure) item |= FITCLOUDREALTIMEMHEALTHEASUREITEM_BLOODPRESSURE;
    FitCloudRealTimeHealthMeasuringParam *param = [FitCloudRealTimeHealthMeasuringParam new];
    param.item = item;
    param.interval = 2;
    param.maxMeasuringMinutes = 2;
    [FitCloudKit requestRealTimeHealthMeasuring:param block:FCWrap(completion)];
}

+ (void)stopRealtimeWithCompletion:(FCDoneBlock)completion {
    FitCloudRealTimeHealthMeasuringParam *param = [FitCloudRealTimeHealthMeasuringParam new];
    param.item = FITCLOUDREALTIMEMHEALTHEASUREITEM_NONE;
    param.interval = 2;
    param.maxMeasuringMinutes = 1;
    [FitCloudKit requestRealTimeHealthMeasuring:param block:FCWrap(completion)];
}

#pragma mark Siferblatlar

+ (void)fetchWatchfacesWithCompletion:(void (^)(BOOL, NSInteger, NSArray<NSDictionary<NSString *, NSNumber *> *> *))completion {
    [FitCloudKit getWatchfaceUIInformationWithBlock:^(BOOL succeed, FitCloudWatchfaceUIInfo *faceUI, NSError *error) {
        NSMutableArray *slots = [NSMutableArray array];
        for (FitCloudWatchfaceSlot *s in faceUI.slots) {
            [slots addObject:@{
                @"index": @(s.slotIndex),
                @"number": @(s.watchfaceNo),
                @"version": @(s.watchfaceVersion),
                @"type": @((NSInteger)s.slotType),
                @"hidden": @(s.hidden),
            }];
        }
        NSInteger current = faceUI ? (NSInteger)faceUI.slotIndexOfCurrentWatchface : -1;
        FCMain(^{ completion(succeed && faceUI != nil, current, slots); });
    }];
}

+ (void)switchToWatchfaceSlot:(NSInteger)slot completion:(FCDoneBlock)completion {
    [FitCloudKit toggleWatchfaceWithSlotIndex:slot modulesStyleArray:nil completion:^(BOOL success, NSError *error) {
        if (completion) {
            FCMain(^{ completion(success, error); });
        }
    }];
}

@end
