/*
  Control del PC desde la Bitácora (ESP8266 / ESP-12E).
  Placa: NodeMCU 1.0 (ESP-12E). Librería: PubSubClient.
  No hay claves en el código: se cargan una vez por USB (115200) con
  CFG<tab>red<tab>clave_wifi<tab>codigo<tab>MAC_del_PC
*/
#include <ESP8266WiFi.h>
#include <WiFiClientSecureBearSSL.h>
#include <WiFiUdp.h>
#include <EEPROM.h>
#include <PubSubClient.h>
#include <bearssl/bearssl.h>
#include <time.h>

const char* BROKER = "broker.hivemq.com";
const uint16_t BROKER_PORT = 8883;
const uint16_t AGENT_PORT = 47808;

struct Config { uint32_t magic; char ssid[33]; char pass[65]; char key[33]; uint8_t mac[6]; } cfg;
const uint32_t MAGIC = 0x50433101;

BearSSL::WiFiClientSecure net;
PubSubClient mqtt(net);
WiFiUDP udp;
String topicCmd, topicState, line, order;
uint64_t lastCmd = 0;
uint32_t seen = 0, sleepUntil = 0, lastState = 0, lastTry = 0, watching = 0, linked = 0;
bool pcOn = false;

bool configured() { return cfg.magic == MAGIC; }
String hex(const uint8_t* b, size_t n) {
  String s; char t[3];
  for (size_t i = 0; i < n; i++) { sprintf(t, "%02x", b[i]); s += t; }
  return s;
}
String sign(const String& text) {
  br_hmac_key_context kc; br_hmac_context ctx; uint8_t out[32];
  br_hmac_key_init(&kc, &br_sha256_vtable, cfg.key, strlen(cfg.key));
  br_hmac_init(&ctx, &kc, 0);
  br_hmac_update(&ctx, text.c_str(), text.length());
  br_hmac_out(&ctx, out);
  return hex(out, 32);
}
/* Separa "tipo|número|firma" y comprueba la firma. */
bool verify(const String& msg, String& type, String& stamp) {
  int a = msg.indexOf('|'), b = msg.lastIndexOf('|');
  if (a < 0 || b <= a || sign(msg.substring(0, b)) != msg.substring(b + 1)) return false;
  type = msg.substring(0, a);
  stamp = msg.substring(a + 1, b);
  return true;
}
uint64_t nowMs() { time_t t = time(nullptr); return t < 1700000000 ? 0 : (uint64_t)t * 1000ULL; }

void publishState() {
  uint64_t t = nowMs();
  if (!t || !mqtt.connected()) return;
  char num[21]; snprintf(num, sizeof num, "%llu", t);
  char ack[21]; snprintf(ack, sizeof ack, "%llu", lastCmd);   // última orden aceptada
  String m = String("st|") + num + "|" + (pcOn ? "on" : "off") + "|" + ack;
  mqtt.publish(topicState.c_str(), (m + "|" + sign(m)).c_str());
  lastState = millis();
}

void wake() {
  uint8_t p[102];
  memset(p, 0xFF, 6);
  for (int i = 1; i <= 16; i++) memcpy(p + i * 6, cfg.mac, 6);
  IPAddress all = IPAddress((uint32_t)WiFi.localIP() | ~(uint32_t)WiFi.subnetMask());
  for (int i = 0; i < 5; i++) {
    udp.beginPacket(all, 9); udp.write(p, sizeof p); udp.endPacket();
    delay(100);
  }
  Serial.println("WOL enviado");
}

/* La firma puede traer "tipo|momento|firma"; el momento impide repetir órdenes viejas. */
void onMessage(char*, byte* payload, unsigned int length) {
  String msg, type, stamp;
  for (unsigned int i = 0; i < length; i++) msg += (char)payload[i];
  if (!verify(msg, type, stamp)) return;
  uint64_t t = strtoull(stamp.c_str(), nullptr, 10), now = nowMs();
  if (!now || t + 120000ULL < now || t > now + 120000ULL) return;
  if (type == "status") { watching = millis(); publishState(); return; }
  if (t <= lastCmd || (type != "on" && type != "sleep" && type != "off")) return;
  lastCmd = t;
  Serial.println("orden " + type);
  EEPROM.put(sizeof cfg, lastCmd); EEPROM.commit();   // tras reiniciar no se repite una orden vieja
  if (type == "on") { sleepUntil = 0; wake(); }
  else if (type == "sleep" || type == "off") { order = type; sleepUntil = millis() + 15000; }
  publishState();
}

/* El programa del PC avisa cada pocos segundos; se le contesta con la orden pendiente. */
void agent() {
  int n = udp.parsePacket();
  if (!n) return;
  char buf[160];
  int got = udp.read(buf, sizeof buf - 1);
  if (got <= 0) return;
  buf[got] = 0;
  String type, stamp;
  if (!verify(String(buf), type, stamp) || type != "pc") return;
  seen = millis();
  bool sleeping = sleepUntil && (int32_t)(sleepUntil - millis()) > 0;
  String r = (sleeping ? order : String("ok")) + "|" + stamp;
  r += "|" + sign(r);
  udp.beginPacket(udp.remoteIP(), udp.remotePort()); udp.print(r); udp.endPacket();
  // La orden se repite hasta que vence, por si se pierde un paquete.
  if (sleeping) Serial.println(order + " enviado al PC");
}

void startWifi() {
  WiFi.persistent(false);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(cfg.ssid, cfg.pass);
  br_sha256_context sha; uint8_t out[32];
  String t = String("topic:") + cfg.key;
  br_sha256_init(&sha); br_sha256_update(&sha, t.c_str(), t.length()); br_sha256_out(&sha, out);
  String base = "bt/" + hex(out, 12);
  topicCmd = base + "/cmd";
  topicState = base + "/st";
  configTime(0, 0, "pool.ntp.org", "time.google.com");
  udp.begin(AGENT_PORT);
}

void configure(String s) {
  String f[5]; int from = 0;
  for (int i = 0; i < 5; i++) {
    int to = s.indexOf('\t', from);
    f[i] = s.substring(from, to < 0 ? s.length() : to);
    if (to < 0 && i < 4) { Serial.println("CFG incompleta"); return; }
    from = to + 1;
  }
  Config c = {};
  c.magic = MAGIC;
  unsigned m[6];
  if (f[1].length() > 32 || f[2].length() > 64 || f[3].length() != 32 ||
      sscanf(f[4].c_str(), "%x-%x-%x-%x-%x-%x", m, m + 1, m + 2, m + 3, m + 4, m + 5) != 6) { Serial.println("CFG inválida"); return; }
  strcpy(c.ssid, f[1].c_str()); strcpy(c.pass, f[2].c_str()); strcpy(c.key, f[3].c_str());
  for (int i = 0; i < 6; i++) c.mac[i] = m[i];
  EEPROM.put(0, c); EEPROM.commit();
  Serial.println("CFG guardada");
  delay(200);
  ESP.restart();
}

void setup() {
  Serial.begin(115200);
  EEPROM.begin(sizeof cfg + sizeof lastCmd);
  EEPROM.get(0, cfg);
  EEPROM.get(sizeof cfg, lastCmd);
  if (lastCmd > 4000000000000ULL) lastCmd = 0;   // memoria sin usar
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, HIGH);
  net.setInsecure();   // los mensajes van firmados con el código; TLS solo evita que se lean
  mqtt.setServer(BROKER, BROKER_PORT);
  mqtt.setCallback(onMessage);
  mqtt.setBufferSize(384);
  if (configured()) startWifi();
  Serial.println(configured() ? "\nLISTO" : "\nSIN CONFIGURAR");
}

void loop() {
  while (Serial.available()) {
    char c = Serial.read();
    if (c == '\n') {
      line.replace("\r", "");
      if (line.startsWith("CFG\t")) configure(line);
      else if (line == "?") Serial.printf("cfg=%d wifi=%d ip=%s mqtt=%d pc=%d heap=%u\n", configured(), WiFi.status() == WL_CONNECTED,
        WiFi.localIP().toString().c_str(), mqtt.connected(), pcOn, ESP.getFreeHeap());
      line = "";
    } else if (line.length() < 200) line += c;
  }
  if (!configured()) return;
  if (mqtt.connected()) linked = millis();
  else if (millis() - linked > 600000) ESP.restart();   // 10 minutos sin conexión: empezar de nuevo
  if (WiFi.status() != WL_CONNECTED) return;
  agent();
  bool on = seen && millis() - seen < 9000;
  if (on != pcOn) { pcOn = on; publishState(); }
  if (!mqtt.connected()) {
    if (!lastTry || millis() - lastTry > 10000) {
      lastTry = millis();
      String id = "bt-" + String(ESP.getChipId(), HEX) + "-" + String(random(0xffff), HEX);
      if (mqtt.connect(id.c_str())) { mqtt.subscribe(topicCmd.c_str()); publishState(); Serial.println("MQTT conectado"); }
      else Serial.printf("MQTT error %d\n", mqtt.state());
    }
  } else {
    mqtt.loop();
    // Solo informa seguido mientras alguien mira la pantalla "Mi PC".
    if (watching && millis() - watching < 12000 && millis() - lastState > 3000) publishState();
  }
  digitalWrite(LED_BUILTIN, mqtt.connected() ? HIGH : LOW);   // LED encendido = sin conexión
}
