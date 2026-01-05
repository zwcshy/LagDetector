//
//  LagInfo.m
//  LagDetection
//
//  卡死信息
//

#import "LagInfo.h"
#import "LagSystemInfo.h"
#import "LagMemoryUsage.h"

@implementation LagInfo

- (instancetype)initWithDuration:(NSTimeInterval)duration
                       timestamp:(NSDate *)timestamp
                    stackTraces:(NSArray<NSString *> *)stackTraces
                      currentFPS:(double)currentFPS
                     systemInfo:(LagSystemInfo *)systemInfo {
    self = [super init];
    if (self) {
        _duration = duration;
        _timestamp = timestamp ?: [NSDate date];
        _stackTraces = stackTraces ?: @[];
        _currentFPS = currentFPS;
        _systemInfo = systemInfo;
    }
    return self;
}

#pragma mark - NSCoding

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _duration = [coder decodeDoubleForKey:@"duration"];
        _timestamp = [coder decodeObjectOfClass:[NSDate class] forKey:@"timestamp"];
        _stackTraces = [coder decodeObjectOfClasses:[NSSet setWithObjects:[NSArray class], [NSString class], nil] forKey:@"stackTraces"];
        _currentFPS = [coder decodeDoubleForKey:@"currentFPS"];
        _systemInfo = [coder decodeObjectOfClass:[LagSystemInfo class] forKey:@"systemInfo"];
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeDouble:self.duration forKey:@"duration"];
    [coder encodeObject:self.timestamp forKey:@"timestamp"];
    [coder encodeObject:self.stackTraces forKey:@"stackTraces"];
    [coder encodeDouble:self.currentFPS forKey:@"currentFPS"];
    [coder encodeObject:self.systemInfo forKey:@"systemInfo"];
}

+ (BOOL)supportsSecureCoding {
    return YES;
}

#pragma mark - Dictionary Conversion

- (NSDictionary *)toDictionary {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    
    // 基本信息
    dict[@"duration"] = @(self.duration);
    
    // 时间戳（转换为字符串）
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss.SSS";
    formatter.timeZone = [NSTimeZone localTimeZone];
    dict[@"timestamp"] = [formatter stringFromDate:self.timestamp];
    dict[@"timestampUnix"] = @([self.timestamp timeIntervalSince1970]);
    
    // FPS
    dict[@"currentFPS"] = @(self.currentFPS);
    
    // 堆栈信息
    if (self.stackTraces && self.stackTraces.count > 0) {
        dict[@"stackTraces"] = [self.stackTraces componentsJoinedByString:@"\n"];
    } else {
        dict[@"stackTraces"] = @[];
        dict[@"stackTracesString"] = @"";
    }
    
    // 系统信息
    if (self.systemInfo) {
        NSMutableDictionary *systemInfoDict = [NSMutableDictionary dictionary];
        systemInfoDict[@"deviceModel"] = self.systemInfo.deviceModel ?: @"";
        systemInfoDict[@"systemVersion"] = self.systemInfo.systemVersion ?: @"";
        systemInfoDict[@"cpuUsage"] = @(self.systemInfo.cpuUsage);
        systemInfoDict[@"cpuUsagePercent"] = @(self.systemInfo.cpuUsage * 100.0);
        
        // 内存信息
        if (self.systemInfo.memoryUsage) {
            NSMutableDictionary *memoryDict = [NSMutableDictionary dictionary];
            memoryDict[@"usedMB"] = @(self.systemInfo.memoryUsage.used / (1024.0 * 1024.0));
            memoryDict[@"totalMB"] = @(self.systemInfo.memoryUsage.total / (1024.0 * 1024.0));
            memoryDict[@"availableMB"] = @(self.systemInfo.memoryUsage.available / (1024.0 * 1024.0));
            systemInfoDict[@"memoryUsage"] = memoryDict;
        }
        
        dict[@"systemInfo"] = systemInfoDict;
    }
    
    return [dict copy];
}

@end

