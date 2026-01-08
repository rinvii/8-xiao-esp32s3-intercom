#include <Arduino.h>
#include <WiFi.h>
#include <WiFiUdp.h>
#include <driver/i2s_pdm.h>

// Config
const char *ssid = "Hill";
const char *password = "***";
const char *friend_ip = "192.168.1.140";
const int udp_port = 4444;

#define SAMPLE_RATE 48000
#define I2S_CLK_PIN 42
#define I2S_DATA_PIN 41

// Globals
WiFiUDP udp;
i2s_chan_handle_t rx_handle = NULL;
QueueHandle_t audioQueue;

#define QUEUE_LEN 50
#define CHUNK_SIZE 512

// Core 0: Record
void audio_capture_task(void *pvParameters) {
  int16_t i2s_buffer[CHUNK_SIZE / 2];
  size_t bytes_read;

  while (true) {
    if (i2s_channel_read(rx_handle, i2s_buffer, sizeof(i2s_buffer), &bytes_read, portMAX_DELAY) == ESP_OK) {
      if (bytes_read > 0) {
        for (int i = 0; i < bytes_read / 2; i++) i2s_buffer[i] <<= 2;
        xQueueSend(audioQueue, i2s_buffer, 0);
      }
    }
  }
}

// Core 1: Broadcast
void setup() {
  Serial.begin(115200);
  delay(2000);

  audioQueue = xQueueCreate(QUEUE_LEN, CHUNK_SIZE);

  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) delay(500);

  i2s_chan_config_t chan_cfg = I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_AUTO, I2S_ROLE_MASTER);
  i2s_new_channel(&chan_cfg, NULL, &rx_handle);
  i2s_pdm_rx_config_t pdm_cfg = {
      .clk_cfg = I2S_PDM_RX_CLK_DEFAULT_CONFIG(SAMPLE_RATE),
      .slot_cfg = I2S_PDM_RX_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_16BIT, I2S_SLOT_MODE_MONO),
      .gpio_cfg = {.clk = (gpio_num_t)I2S_CLK_PIN, .din = (gpio_num_t)I2S_DATA_PIN}};
  i2s_channel_init_pdm_rx_mode(rx_handle, &pdm_cfg);
  i2s_channel_enable(rx_handle);

  xTaskCreatePinnedToCore(audio_capture_task, "MicTask", 4096, NULL, 10, NULL, 0);
  Serial.printf("Streaming to %s:%d\n", friend_ip, udp_port);
}

void loop() {
  int16_t tx_buffer[CHUNK_SIZE / 2];
  if (xQueueReceive(audioQueue, tx_buffer, portMAX_DELAY)) {
    udp.beginPacket(friend_ip, udp_port);
    udp.write((const uint8_t *)tx_buffer, CHUNK_SIZE);
    udp.endPacket();
  }
}
