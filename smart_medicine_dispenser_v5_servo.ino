
#include <Arduino.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <AccelStepper.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <Preferences.h>
#include <time.h>
#include <ESP32Servo.h>   


#define WIFI_SSID          "---"
#define WIFI_PASSWORD      "---"
#define FB_HOST            "smart-medicine-dispenser-a1d81-default-rtdb.firebaseio.com"
#define FB_SECRET          "Dkfd1GZL83CQbDhp4vnwyPchruhhNqRKBqX20sMJ"
#define DEVICE_ID          "dispenser_001"
#define TZ_OFFSET_SEC      10800   


#define PIN_BUZZER         14
#define PIN_BTN_SKIP       27
#define PIN_BTN_SNOOZE     26
#define PIN_BTN_EMERGENCY  25
#define PIN_IR             33

#define PIN_STEP           13
#define PIN_DIR            12


#define T_BUZZ_INITIAL     (5UL  * 60000UL)
#define T_DOSE_WINDOW      (10UL * 60000UL)
#define T_REMINDER_AFTER   (30UL * 60000UL)
#define T_REMINDER_DUR     (1UL  * 60000UL)
#define T_WAIT_MISSED      (5UL  * 60000UL)
#define T_SNOOZE           (5UL  * 60000UL)
#define T_TAKEN_DISPLAY    10000UL
#define T_MISSED_DISPLAY   10000UL
#define T_EMERGENCY_HOLD   30000UL
#define IR_HOLD_MS         1000UL
#define IR_LOCK_MS         60000UL
#define DEBOUNCE_MS        50UL
#define IR_ACTIVE_LOW      true


#define MOTOR_MAX_SPEED    4000.0f   
#define MOTOR_ACCEL        5000.0f   
static const long STEPS_PER_DOSE = 457;  


#define EMERG_ON_MS        100
#define EMERG_OFF_MS       100


#define PIN_SERVO          4      
#define SERVO_OPEN         10     
#define SERVO_CLOSED       115   
#define SERVO_STEP_DEG     5      
#define SERVO_STEP_MS      20     


#define LCD_ADDR           0x27
#define LCD_COLS           16
#define LCD_ROWS           2


#define NET_WIFI_RETRY_MS  30000UL
#define NET_SCHED_POLL_MS  60000UL
#define NET_SYNC_RETRY_MS  60000UL
#define NET_HTTP_TIMEOUT   10000


#define NVS_NS             "meddis"
#define NVS_BUF_COUNT      "cnt"
#define NVS_BUF_PFX        "e"
#define NVS_SCHED_LEN      "slen"
#define NVS_SCHED_PFX      "s"
#define NVS_DOSE_CNT       "dcnt"
#define BUF_MAX            20
#define DISPENSER_CAPACITY 13


enum State : uint8_t {
    S_IDLE, S_ALERT, S_SNOOZE, S_WAIT, S_TAKEN, S_MISSED, S_EMERGENCY
};

struct Btn {
    uint8_t  pin;
    bool     raw, state;
    uint32_t chg;
    bool     pressed;
};

struct Dose {
    uint8_t h, m;
    char    label[20];
    bool    fired;
};

struct NetEvent {
    char type[24];
    char notes[24];
    char dt[24];
};


LiquidCrystal_I2C lcd(LCD_ADDR, LCD_COLS, LCD_ROWS);
AccelStepper      motor(AccelStepper::DRIVER, PIN_STEP, PIN_DIR);
Servo             gateServo;
Preferences       prefs;


static State    state        = S_IDLE;
static State    prevState    = S_IDLE;
static uint32_t stateMs      = 0;
static bool     buzzOn       = false;
static bool     buzzPhys     = false;
static uint32_t buzzTogMs    = 0;
static bool     irHeld       = false;
static uint32_t irHeldMs     = 0;
static bool     irLocked     = false;
static uint32_t irLockedMs   = 0;
static bool     motorGoing   = false;


static int      servoTarget  = SERVO_CLOSED;  
static int      servoCurrent = SERVO_CLOSED;  
static uint32_t servoStepMs  = 0;           
static bool     servoMoving  = false;
static bool     reminderFired= false;
static uint32_t reminderMs   = 0;
static bool     inWindow     = false;
static uint32_t alertStartMs = 0;
static uint32_t lcdMs        = 0;

static Btn bSkip   = { PIN_BTN_SKIP,      HIGH, HIGH, 0, false };
static Btn bSnooze = { PIN_BTN_SNOOZE,    HIGH, HIGH, 0, false };
static Btn bEmerg  = { PIN_BTN_EMERGENCY, HIGH, HIGH, 0, false };

static Dose    sched[8];
static uint8_t schedLen        = 0;
static int8_t  activeDose      = -1;
static int     lastFiredMinute = -1;

static int     dosesLeft       = -1;

static bool     wifiOk         = false;
static bool     ntpOk          = false;
static bool     cfgTimeDone    = false;
static bool     bootDone       = false;
static uint32_t bootWaitMs     = 0;
static uint32_t wifiRetryMs    = 0;
static uint32_t schedPollMs    = 0;
static uint32_t syncRetryMs    = 0;
static bool     syncNeeded     = false;
static int      lastSyncedCount= -99;
static uint32_t counterSyncMs  = 0;

static NetEvent netQ[8];
static uint8_t  netQHead = 0, netQTail = 0;
#define NETQ_NEXT(x) (((x)+1)%8)


static bool localNow(struct tm &t) {
    time_t e = time(nullptr);
    if (e < 1000000000UL) return false;
    localtime_r(&e, &t); return true;
}

static void nowStr(char *buf, size_t len) {
    struct tm t;
    if (localNow(t))
        snprintf(buf, len, "%04d-%02d-%02d %02d:%02d:%02d",
                 t.tm_year+1900, t.tm_mon+1, t.tm_mday,
                 t.tm_hour, t.tm_min, t.tm_sec);
    else strncpy(buf, "no-ntp", len);
}

static void now12h(char *buf, size_t len) {
    struct tm t;
    if (!localNow(t)) { strncpy(buf, "  --:--:-- --", len); return; }
    int h12 = t.tm_hour % 12; if (h12 == 0) h12 = 12;
    snprintf(buf, len, "%2d:%02d:%02d %s",
             h12, t.tm_min, t.tm_sec,
             t.tm_hour < 12 ? "AM" : "PM");
}


static int  bufCount()        { return prefs.getInt(NVS_BUF_COUNT, 0); }
static void bufSetCount(int n){ prefs.putInt(NVS_BUF_COUNT, n); }

static void bufPush(const String &json) {
    int n = bufCount();
    if (n >= BUF_MAX) {
        for (int i = 0; i < n-1; i++) {
            String k1 = String(NVS_BUF_PFX)+i;
            String k2 = String(NVS_BUF_PFX)+(i+1);
            prefs.putString(k1.c_str(), prefs.getString(k2.c_str(),""));
        }
        n--;
    }
    prefs.putString((String(NVS_BUF_PFX)+n).c_str(), json);
    bufSetCount(n+1); syncNeeded = true;
}

static void bufClear() {
    int n = bufCount();
    for (int i = 0; i < n; i++)
        prefs.remove((String(NVS_BUF_PFX)+i).c_str());
    bufSetCount(0); syncNeeded = false;
}

static void saveScheduleNVS() {
    prefs.putInt(NVS_SCHED_LEN, schedLen);
    for (int i = 0; i < schedLen; i++) {
        char val[32];
        snprintf(val, 32, "%02d:%02d|%s", sched[i].h, sched[i].m, sched[i].label);
        prefs.putString((String(NVS_SCHED_PFX)+i).c_str(), val);
    }
}

static void loadScheduleNVS() {
    int n = prefs.getInt(NVS_SCHED_LEN, 0);
    if (n <= 0 || n > 8) return;
    schedLen = 0;
    for (int i = 0; i < n; i++) {
        String val = prefs.getString((String(NVS_SCHED_PFX)+i).c_str(), "");
        if (val.length() < 5) continue;
        int sep = val.indexOf('|'); if (sep < 0) continue;
        int h = 0, m = 0; sscanf(val.c_str(), "%d:%d", &h, &m);
        sched[schedLen].h = (uint8_t)constrain(h,0,23);
        sched[schedLen].m = (uint8_t)constrain(m,0,59);
        sched[schedLen].fired = false;
        String lbl = val.substring(sep+1);
        strncpy(sched[schedLen].label, lbl.c_str(), 19);
        sched[schedLen].label[19] = '\0';
        schedLen++;
    }
    Serial.printf("[NVS] %d doses loaded\n", schedLen);
}

static void saveDoseCounter() { prefs.putInt(NVS_DOSE_CNT, dosesLeft); }
static void loadDoseCounter()  {
    dosesLeft = prefs.getInt(NVS_DOSE_CNT, -1);
    Serial.printf("[NVS] Doses left: %d\n", dosesLeft);
}
static void decrementDoseCounter() {
    if (dosesLeft <= 0) return;
    dosesLeft--; saveDoseCounter();
    Serial.printf("[COUNTER] %d remaining\n", dosesLeft);
}


static void lcdShow(const char *r0, const char *r1 = "") {
    lcd.clear();
    lcd.setCursor(0,0); lcd.print(r0);
    lcd.setCursor(0,1); lcd.print(r1);
}

static void lcdUpdate() {
    char r0[17], r1[17];
    switch (state) {
        case S_IDLE: {
            if (ntpOk) {
                char tb[14]; now12h(tb, 14);
                snprintf(r0, 17, "%s%c", tb, wifiOk ? '*' : '!');
            } else snprintf(r0, 17, "  No NTP yet    ");

            if (schedLen == 0 || !ntpOk) {
                snprintf(r1, 17, " No schedule    ");
            } else {
                struct tm t; int best = 99999;
                if (localNow(t)) {
                    int now = t.tm_hour*60 + t.tm_min;
                    for (int i = 0; i < schedLen; i++) {
                        int d = sched[i].h*60 + sched[i].m - now;
                        if (d < 0) d += 1440;
                        if (d < best) best = d;
                    }
                }
                if      (best == 0)  snprintf(r1, 17, " Dose time NOW! ");
                else if (best < 60)  snprintf(r1, 17, " Next: %3d min  ", best);
                else                 snprintf(r1, 17, " Next:%2dh %02dm   ", best/60, best%60);
            }
            lcd.clear();
            lcd.setCursor(0,0); lcd.print(r0);
            lcd.setCursor(0,1); lcd.print(r1);
            break;
        }
        case S_ALERT:     lcdShow(" Time for Dose! ", "Take your meds  "); break;
        case S_SNOOZE:    lcdShow("    Snoozed     ", "Reminder Soon..."); break;
        case S_WAIT:      lcdShow("  Please Take   ", "  Dose Now!     "); break;
        case S_TAKEN:     lcdShow("  Dose Taken!   ", "  Well Done!    "); break;
        case S_MISSED:    lcdShow("  Dose Missed   ", "Contact Doctor  "); break;
        case S_EMERGENCY: lcdShow("** EMERGENCY ** ", "Call for Help!! "); break;
    }
}


static void netQueueEvent(const char *type, const char *notes) {
    NetEvent ev;
    strncpy(ev.type,  type,  23); ev.type[23]  = '\0';
    strncpy(ev.notes, notes, 23); ev.notes[23] = '\0';
    nowStr(ev.dt, 24);
    uint8_t next = NETQ_NEXT(netQTail);
    if (next == netQHead) return;
    netQ[netQTail] = ev; netQTail = next;
}


static void enterState(State s) {
    state = s; stateMs = millis();
    switch (s) {
        case S_IDLE:      buzzOn=false; irLocked=false; reminderFired=false; activeDose=-1; break;
        case S_ALERT:     irLocked=false; reminderFired=false; alertStartMs=millis(); break;
        case S_SNOOZE:
        case S_WAIT:
        case S_TAKEN:     buzzOn=false; break;
        case S_MISSED:    buzzOn=false; irLocked=true; break;
        case S_EMERGENCY: irLocked=true; break;
    }
}

static void tickState() {
    uint32_t now = millis(), elapsed = now - stateMs;
    switch (state) {
        case S_ALERT:
            inWindow = (elapsed < T_DOSE_WINDOW);
            if      (elapsed < T_BUZZ_INITIAL)   buzzOn = true;
            else if (elapsed < T_REMINDER_AFTER) buzzOn = false;
            else if (!reminderFired)             { reminderFired=true; reminderMs=now; buzzOn=true; }
            else if ((now-reminderMs)>=T_REMINDER_DUR) { buzzOn=false; enterState(S_WAIT); }
            break;
        case S_SNOOZE:
            if (elapsed >= T_SNOOZE) { reminderFired=false; enterState(S_ALERT); }
            break;
        case S_WAIT:
            if (elapsed >= T_WAIT_MISSED) { netQueueEvent("DOSE_MISSED",""); enterState(S_MISSED); }
            break;
        case S_TAKEN:
            if (elapsed >= T_TAKEN_DISPLAY) enterState(S_IDLE);
            break;
        case S_MISSED:
            if (elapsed >= T_MISSED_DISPLAY) enterState(S_IDLE);
            break;
        case S_EMERGENCY:
            if (elapsed >= T_EMERGENCY_HOLD) {
                buzzOn=false; buzzPhys=false; digitalWrite(PIN_BUZZER,LOW);
                enterState(S_IDLE);
            }
            break;
        default: break;
    }
}


static void tickBtn(Btn &b) {
    bool r = digitalRead(b.pin);
    if (r != b.raw) { b.chg=millis(); b.raw=r; }
    if ((millis()-b.chg) >= DEBOUNCE_MS) {
        if (b.state==HIGH && r==LOW) b.pressed=true;
        b.state=r;
    }
}

static void handleButtons() {
    tickBtn(bSkip); tickBtn(bSnooze); tickBtn(bEmerg);

    if (bEmerg.pressed) {
        bEmerg.pressed = false;
        if (state == S_EMERGENCY) {
            buzzOn=false; buzzPhys=false; digitalWrite(PIN_BUZZER,LOW);
            enterState(S_IDLE);
        } else {
            enterState(S_EMERGENCY);
            netQueueEvent("EMERGENCY","");
        }
        return;
    }

    bool act = (state==S_ALERT || state==S_SNOOZE || state==S_WAIT);
    if (bSkip.pressed) {
        bSkip.pressed=false;
        if (act) { buzzOn=false; netQueueEvent("DOSE_SKIPPED",""); enterState(S_MISSED); }
    }
    if (bSnooze.pressed) {
        bSnooze.pressed=false;
        if (state==S_ALERT || state==S_WAIT) {
            buzzOn=false; netQueueEvent("DOSE_SNOOZED",""); enterState(S_SNOOZE);
        }
    }
}


static void handleIR() {
    bool relevant = (state==S_ALERT || state==S_SNOOZE || state==S_WAIT);
    if (irLocked && (millis()-irLockedMs) < IR_LOCK_MS) { irHeld=false; return; }
    if (!relevant) { irHeld=false; return; }

    bool active = (digitalRead(PIN_IR) == (IR_ACTIVE_LOW ? LOW : HIGH));
    if (active) {
        if (!irHeld) { irHeld=true; irHeldMs=millis(); }
        else if ((millis()-irHeldMs) >= IR_HOLD_MS) {
            irLocked=true; irLockedMs=millis(); irHeld=false; buzzOn=false;
            // 1. Open gate slowly
            openGate();
            // 2. Rotate stepper to next slot
            long target = motor.currentPosition() + STEPS_PER_DOSE;
            motor.moveTo(target);
            motor.enableOutputs();   // energise coils
            motorGoing = true;
            Serial.printf("[STEPPER] Moving to %ld (steps=%ld)\n",
                          target, (long)STEPS_PER_DOSE);
            decrementDoseCounter();

            uint32_t elapsedSec = (millis()-alertStartMs)/1000UL;
            int delayMin = (int)(elapsedSec/60);
            char nb[32];
            if (inWindow && delayMin <= 1) strncpy(nb, "on_time", sizeof(nb));
            else                           snprintf(nb, sizeof(nb), "late_%dmin", delayMin);
            netQueueEvent("DOSE_TAKEN", nb);
            enterState(S_TAKEN);
        }
    } else irHeld = false;
}


static void servoMoveTo(int targetAngle) {
    servoTarget = constrain(targetAngle, SERVO_OPEN, SERVO_CLOSED);
    servoMoving = true;
}


static void openGate()  { servoMoveTo(SERVO_OPEN);   }
static void closeGate() { servoMoveTo(SERVO_CLOSED); }


static void handleServo() {
    if (!servoMoving) return;

    uint32_t now = millis();
    if (now - servoStepMs < SERVO_STEP_MS) return;   
    servoStepMs = now;

    if (servoCurrent < servoTarget) {
        servoCurrent = min(servoCurrent + SERVO_STEP_DEG, servoTarget);
    } else if (servoCurrent > servoTarget) {
        servoCurrent = max(servoCurrent - SERVO_STEP_DEG, servoTarget);
    }

    gateServo.write(servoCurrent);

    if (servoCurrent == servoTarget) {
        servoMoving = false;
        Serial.printf("[SERVO] Reached %d°\n", servoCurrent);
    }
}


static void handleBuzzer() {
    if (state == S_EMERGENCY) {
        uint32_t now = millis();
        if (now >= buzzTogMs) {
            buzzPhys = !buzzPhys;
            digitalWrite(PIN_BUZZER, buzzPhys ? HIGH : LOW);
            buzzTogMs = now + (buzzPhys ? EMERG_ON_MS : EMERG_OFF_MS);
        }
        return;
    }
    if (buzzOn != buzzPhys) {
        buzzPhys = buzzOn;
        digitalWrite(PIN_BUZZER, buzzPhys ? HIGH : LOW);
    }
}


static void checkSchedule() {
    if (schedLen==0 || !ntpOk) return;
    struct tm t; if (!localNow(t)) return;
    static int lastDay = -1;
    if (t.tm_mday != lastDay) {
        for (int i=0;i<schedLen;i++) sched[i].fired=false;
        lastFiredMinute=-1; lastDay=t.tm_mday;
    }
    for (int i=0;i<schedLen;i++) {
        if (sched[i].fired) continue;
        if (t.tm_hour==sched[i].h && t.tm_min==sched[i].m) {
            int nowMin = t.tm_hour*60+t.tm_min;
            if (nowMin==lastFiredMinute) continue;
            sched[i].fired=true; lastFiredMinute=nowMin;
            activeDose=i; reminderFired=false;
            enterState(S_ALERT); return;
        }
    }
}


static bool isOnline() { return (WiFi.status()==WL_CONNECTED); }

static String fbUrl(const char *path) {
    return String("https://") + FB_HOST +
           "/dispensers/" + DEVICE_ID + path +
           "?auth=" + FB_SECRET;
}

static int fbHttp(const char *method, const char *path, const String &body) {
    WiFiClientSecure client; client.setInsecure();
    HTTPClient http;
    if (!http.begin(client, fbUrl(path))) return -1;
    http.setTimeout(NET_HTTP_TIMEOUT);
    http.addHeader("Content-Type","application/json");
    int code = -1;
    if      (strcmp(method,"POST")==0) code=http.POST((uint8_t*)body.c_str(),body.length());
    else if (strcmp(method,"PUT") ==0) code=http.PUT ((uint8_t*)body.c_str(),body.length());
    else if (strcmp(method,"GET") ==0) code=http.GET();
    http.end(); return code;
}

static bool fbGet(const char *path, String &out) {
    WiFiClientSecure client; client.setInsecure();
    HTTPClient http;
    if (!http.begin(client, fbUrl(path))) return false;
    http.setTimeout(NET_HTTP_TIMEOUT);
    int code = http.GET(); out=http.getString(); http.end();
    return (code==200);
}

static void syncCounterToFirebase() {
    if (!isOnline() || !ntpOk || !bootDone || dosesLeft<0) return;
    JsonDocument doc; doc["remaining"]=dosesLeft;
    String out; serializeJson(doc,out);
    fbHttp("PUT","/counter.json",out);
}

static String buildEventJson(const char *type, const char *notes, const char *dt) {
    JsonDocument doc;
    doc["device_id"]=DEVICE_ID; doc["event"]=type;
    doc["notes"]=notes; doc["datetime"]=dt;
    doc["timestamp"]=(uint32_t)time(nullptr);
    if (activeDose>=0 && activeDose<schedLen)
        doc["dose_label"]=sched[activeDose].label;
    String out; serializeJson(doc,out); return out;
}

static bool sendEvent(const NetEvent &ev) {
    String body = buildEventJson(ev.type,ev.notes,ev.dt);
    int code = fbHttp("POST","/events.json",body);
    if (code!=200 && code!=201) return false;
    JsonDocument sd; sd["event"]=ev.type; sd["notes"]=ev.notes; sd["datetime"]=ev.dt;
    String sb; serializeJson(sd,sb);
    fbHttp("PUT","/status.json",sb);
    return true;
}

static void netDrainQueue() {
    while (netQHead != netQTail) {
        NetEvent &ev = netQ[netQHead];
        if (!sendEvent(ev)) {
            bufPush(buildEventJson(ev.type,ev.notes,ev.dt));
            netQHead=NETQ_NEXT(netQHead); break;
        }
        netQHead=NETQ_NEXT(netQHead);
    }
}

static void netSyncBuffer() {
    int n=bufCount(); if (n==0) { syncNeeded=false; return; }
    int ok=0;
    for (int i=0;i<n;i++) {
        String body=prefs.getString((String(NVS_BUF_PFX)+i).c_str(),"");
        if (body.length()==0) { ok++; continue; }
        int code=fbHttp("POST","/events.json",body);
        if (code==200||code==201) { ok++; delay(150); } else break;
    }
    if (ok==n) bufClear();
    Serial.printf("[NET] Sync %d/%d\n",ok,n);
}

static void parseSchedule(const String &json) {
    if (json=="null"||json.length()<2) { schedLen=0; return; }
    JsonDocument doc;
    if (deserializeJson(doc,json)!=DeserializationError::Ok) return;
    schedLen=0;
    for (JsonPair kv : doc.as<JsonObject>()) {
        if (schedLen>=8) break;
        const char *ts=kv.value()["time"] |"00:00";
        const char *lb=kv.value()["label"]|"Dose";
        int h=0,m=0; sscanf(ts,"%d:%d",&h,&m);
        sched[schedLen].h=(uint8_t)constrain(h,0,23);
        sched[schedLen].m=(uint8_t)constrain(m,0,59);
        sched[schedLen].fired=false;
        strncpy(sched[schedLen].label,lb,19); sched[schedLen].label[19]='\0';
        schedLen++;
    }
    Serial.printf("[SCHED] %d doses\n",schedLen);
    saveScheduleNVS();
}

static void netFetchSchedule() {
    String body; if (fbGet("/schedule.json",body)) parseSchedule(body);
}

static void netTick() {
    uint32_t now = millis();

    
    bool cur = isOnline();
    if (!wifiOk && cur)  { wifiOk=true;  Serial.println("[WiFi] Up"); }
    if ( wifiOk && !cur) { wifiOk=false; Serial.println("[WiFi] Down"); }
    if (!wifiOk && (now-wifiRetryMs)>NET_WIFI_RETRY_MS) {
        WiFi.disconnect(); WiFi.begin(WIFI_SSID,WIFI_PASSWORD); wifiRetryMs=now;
    }
    if (!wifiOk) return;

    
    if (!cfgTimeDone) {
        configTime(TZ_OFFSET_SEC,0,"pool.ntp.org","time.google.com");
        cfgTimeDone=true; bootWaitMs=now;
        Serial.println("[NTP] configTime"); return;
    }

    if (!ntpOk) {
        struct tm t;
        if (localNow(t)) {
            ntpOk=true;
            char buf[24]; nowStr(buf,24);
            Serial.print("[NTP] "); Serial.println(buf);
        }
        return;
    }

   
    if (!bootDone) {
        if ((now-bootWaitMs)<1000) return;
        bootDone=true;
        netQueueEvent("DEVICE_ONLINE","v5.1");
        netFetchSchedule(); schedPollMs=now;
        // Sync counter from Firebase
        String cb;
        if (fbGet("/counter.json",cb) && cb!="null") {
            JsonDocument cd;
            if (deserializeJson(cd,cb)==DeserializationError::Ok) {
                int fb=cd["remaining"]|-1;
                if (fb>=0) { dosesLeft=fb; saveDoseCounter(); }
            }
        }
        Serial.println("[NET] Boot done");
    }

   
    if (netQHead!=netQTail) netDrainQueue();

    if (syncNeeded && (now-syncRetryMs)>NET_SYNC_RETRY_MS) {
        netSyncBuffer(); syncRetryMs=now;
    }

    
    if ((now-schedPollMs)>NET_SCHED_POLL_MS) {
        netFetchSchedule(); schedPollMs=now;
    }

    
    if (dosesLeft!=lastSyncedCount && (now-counterSyncMs)>5000) {
        syncCounterToFirebase(); lastSyncedCount=dosesLeft; counterSyncMs=now;
    }
}


void setup() {
    Serial.begin(115200); delay(200);
    pinMode(PIN_BUZZER,       OUTPUT); digitalWrite(PIN_BUZZER,LOW);
    pinMode(PIN_BTN_SKIP,     INPUT_PULLUP);
    pinMode(PIN_BTN_SNOOZE,   INPUT_PULLUP);
    pinMode(PIN_BTN_EMERGENCY,INPUT_PULLUP);
    pinMode(PIN_IR,           INPUT);

    Wire.begin(); lcd.init(); lcd.backlight();
    lcdShow("  MedDispenser  ","   v5.1 Boot... ");

    prefs.begin(NVS_NS,false);
    loadScheduleNVS();
    loadDoseCounter();

    
    
    motor.setMaxSpeed(MOTOR_MAX_SPEED);
    motor.setAcceleration(MOTOR_ACCEL);
    motor.setCurrentPosition(0);
    motor.disableOutputs();   

   


    gateServo.setPeriodHertz(50);             
    gateServo.attach(PIN_SERVO, 500, 2400);    
    servoCurrent = SERVO_CLOSED;
    servoTarget  = SERVO_CLOSED;
    gateServo.write(SERVO_CLOSED);
    delay(400);   

    WiFi.mode(WIFI_STA);
    WiFi.begin(WIFI_SSID,WIFI_PASSWORD);
    

    enterState(S_IDLE);
    Serial.println("[BOOT] Ready");
}

void loop() {
    handleButtons();
    handleIR();
    tickState();
    handleBuzzer();

    if (motorGoing) {
        motor.run();
        if (motor.distanceToGo() == 0) {
            motorGoing = false;
            motor.disableOutputs();  
            Serial.println("[STEPPER] Done — closing gate");
            closeGate();
        }
    }
    handleServo();   
    if (state==S_IDLE) checkSchedule();

    if (state!=prevState) { lcdUpdate(); prevState=state; lcdMs=millis(); }
    else if (state==S_IDLE && (millis()-lcdMs)>=1000) { lcdUpdate(); lcdMs=millis(); }

    netTick();
}
