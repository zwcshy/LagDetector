//
//  LagReporter.m
//  LagDetection
//
//  卡死报告器 - 记录和保存检测结果
//

#import "LagReporter.h"
#import "LagDetectionConfig.h"
#import "LagInfo.h"
#import "LagSystemInfo.h"
#import "LagMemoryUsage.h"
#import "LagDetectionLevel.h"

@interface LagReporter ()

@property (nonatomic, strong) LagDetectionConfig *config;
@property (nonatomic, strong) NSMutableArray<LagInfo *> *reports;
@property (nonatomic, assign) NSInteger maxReportsCount;

@end

@implementation LagReporter

- (instancetype)initWithConfig:(LagDetectionConfig *)config {
    self = [super init];
    if (self) {
        _config = config;
        _reports = [NSMutableArray array];
        _maxReportsCount = 100;  // 最多保存100条报告
    }
    return self;
}

- (void)reportLagInfo:(LagInfo *)lagInfo {
    // 添加到内存缓存
    [self.reports addObject:lagInfo];
    if (self.reports.count > self.maxReportsCount) {
        [self.reports removeObjectAtIndex:0];
    }
    
    // 打印日志
    if (self.config.enableLogging) {
        [self logLagInfo:lagInfo];
    }
    
    // 保存到文件
    if (self.config.saveReportsToFile) {
        [self saveToFile:lagInfo];
    }
}

- (NSArray<LagInfo *> *)getAllReports {
    return [self.reports copy];
}

- (void)clearReports {
    [self.reports removeAllObjects];
}

- (NSString *)exportReportsAsJSON {
    NSMutableArray<NSDictionary *> *jsonArray = [NSMutableArray array];
    
    for (LagInfo *lagInfo in self.reports) {
        NSDictionary *dict = [self lagInfoToDictionary:lagInfo];
        [jsonArray addObject:dict];
    }
    
    NSError *error = nil;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:jsonArray
                                                       options:NSJSONWritingPrettyPrinted
                                                         error:&error];
    
    if (error) {
        NSLog(@"❌ LagReporter: 导出报告失败 - %@", error.localizedDescription);
        return nil;
    }
    
    return [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
}

#pragma mark - Private Methods

- (void)logLagInfo:(LagInfo *)lagInfo {
    LagDetectionLevel logLevel = self.config.logLevel;
    
    if (logLevel <= LagDetectionLevelError) {
        NSLog(@"⚠️ ========== 卡死检测报告 ==========");
        NSLog(@"持续时间: %.2fs", lagInfo.duration);
        NSLog(@"时间戳: %@", lagInfo.timestamp);
        NSLog(@"当前FPS: %.1f", lagInfo.currentFPS);
        NSLog(@"设备: %@", lagInfo.systemInfo.deviceModel);
        NSLog(@"系统版本: %@", lagInfo.systemInfo.systemVersion);
        NSLog(@"内存使用: %@ / %@",
              [self formatBytes:lagInfo.systemInfo.memoryUsage.used],
              [self formatBytes:lagInfo.systemInfo.memoryUsage.total]);
        NSLog(@"====================================");
    }
    
    if (logLevel <= LagDetectionLevelError && lagInfo.stackTraces.count > 0) {
        NSLog(@"堆栈信息:");
        for (NSInteger i = 0; i < lagInfo.stackTraces.count; i++) {
            NSLog(@"[%ld]\n%@", (long)(i + 1), lagInfo.stackTraces[i]);
        }
    }
}

- (void)saveToFile:(LagInfo *)lagInfo {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    
    // 确定保存路径
    NSString *savePath;
    if (self.config.reportSavePath.length > 0) {
        savePath = self.config.reportSavePath;
    } else {
        // 使用默认路径：Documents/LagDetectionReports
        NSURL *documentsURL = [[fileManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
        NSURL *reportsDir = [documentsURL URLByAppendingPathComponent:@"LagDetectionReports"];
        
        // 创建目录（如果不存在）
        [fileManager createDirectoryAtURL:reportsDir withIntermediateDirectories:YES attributes:nil error:nil];
        
        // 生成文件名
        NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
        formatter.dateFormat = @"yyyy-MM-dd_HH-mm-ss";
        NSString *fileName = [NSString stringWithFormat:@"lag_report_%@.json", [formatter stringFromDate:lagInfo.timestamp]];
        savePath = [reportsDir URLByAppendingPathComponent:fileName].path;
    }
    
    // 编码为JSON
    NSDictionary *dict = [self lagInfoToDictionary:lagInfo];
    NSError *error = nil;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:dict
                                                       options:NSJSONWritingPrettyPrinted
                                                         error:&error];
    
    if (error) {
        NSLog(@"❌ LagReporter: 保存报告失败 - %@", error.localizedDescription);
        return;
    }
    
    BOOL success = [jsonData writeToFile:savePath atomically:YES];
    if (success && self.config.enableLogging && self.config.logLevel <= LagDetectionLevelInfo) {
        NSLog(@"✅ LagReporter: 报告已保存到 %@", savePath);
    }
}

- (NSDictionary *)lagInfoToDictionary:(LagInfo *)lagInfo {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSZ";
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    
    return @{
        @"duration": @(lagInfo.duration),
        @"timestamp": [formatter stringFromDate:lagInfo.timestamp],
        @"stackTraces": lagInfo.stackTraces ?: @[],
        @"currentFPS": @(lagInfo.currentFPS),
        @"systemInfo": @{
            @"deviceModel": lagInfo.systemInfo.deviceModel ?: @"",
            @"systemVersion": lagInfo.systemInfo.systemVersion ?: @"",
            @"memoryUsage": @{
                @"used": @(lagInfo.systemInfo.memoryUsage.used),
                @"total": @(lagInfo.systemInfo.memoryUsage.total),
                @"available": @(lagInfo.systemInfo.memoryUsage.available)
            },
            @"cpuUsage": @(lagInfo.systemInfo.cpuUsage)
        }
    };
}

- (NSString *)formatBytes:(int64_t)bytes {
    return [NSByteCountFormatter stringFromByteCount:bytes countStyle:NSByteCountFormatterCountStyleMemory];
}

@end

