% =========================================================================
% PROJE: LTE-GUARD v2.0 (Gelişmiş Cihaz Tespit Sistemi)
% GELİŞTİRİCİ: Mehmet (EEM 3. Sınıf) & Gemini
% DONANIM: Hamgeek Pluto+ SDR
% TARİH: 2026
% =========================================================================

clc; clear; close all;

%% 1. SİSTEM AYARLARI
sdr_ip = 'ip:192.168.2.1'; 
center_freq = 1745e6;     % Önceki adımda bulduğun Uplink frekansını buraya yaz!
sample_rate = 3e6;        % 3 MSPS (İşlemciyi yormadan stabil çalışır)
gain_val = 60;            % Manuel Kazanç
threshold = -36;          % Kalibre ettiğimiz eşik değer (dB)

%% 2. ARAYÜZ OLUŞTURMA (GUI)
hFig = figure('Name', 'LTE-GUARD SYSTEM', 'NumberTitle', 'off', ...
              'Color', [0.1 0.1 0.1], 'Position', [100 100 1000 600]);

% Spektrum Grafiği (Üstte)
subplot(2,1,1);
hAx1 = gca;
hLine1 = plot(nan, nan, 'Color', [0 1 1], 'LineWidth', 1.5);
grid on; title('Canlı RF Spektrumu', 'Color', 'w');
xlabel('Frekans (MHz)'); ylabel('Güç (dB)');
set(hAx1, 'Color', 'k', 'XColor', 'w', 'YColor', 'w', 'YLim', [-100 -20]);

% Zaman Grafiği (Altta - Osiloskop Modu)
subplot(2,1,2);
hAx2 = gca;
hLine2 = animatedline('Color', [0 1 0], 'LineWidth', 2);
grid on; title('Zaman İçindeki Sinyal Gücü (Time Domain)', 'Color', 'w');
xlabel('Zaman (Örnek)'); ylabel('Ortalama Güç (dB)');
set(hAx2, 'Color', 'k', 'XColor', 'w', 'YColor', 'w', 'YLim', [-80 -20]);

% Durum Paneli (Alarm Işığı)
hStatus = uicontrol('Style', 'text', 'String', 'TARANIYOR...', ...
                    'Position', [20 550 150 40], ...
                    'BackgroundColor', 'g', 'FontSize', 12, 'FontWeight', 'bold');

%% 3. DONANIM BAĞLANTISI
disp('Sistem başlatılıyor...');
try
    rx = sdrrx('Pluto', 'RadioID', sdr_ip, ...
               'CenterFrequency', center_freq, ...
               'BasebandSampleRate', sample_rate, ...
               'OutputDataType', 'double', ...
               'GainSource', 'Manual', 'Gain', gain_val, ...
               'SamplesPerFrame', 4096);
    disp('Pluto+ Bağlandı ve Hazır.');
catch
    errordlg('SDR Bulunamadı! IP adresini kontrol et.', 'Donanım Hatası');
    return;
end

%% 4. KAYIT DOSYASI (LOGGING)
logFile = fopen('tespit_loglari.txt', 'a');
fprintf(logFile, '--- YENİ OTURUM BAŞLADI: %s ---\n', datestr(now));

%% 5. ANA DÖNGÜ
counter = 0;
runLoop = true;
f_axis = linspace(-sample_rate/2, sample_rate/2, 4096) + center_freq; % Frekans ekseni

disp('İzleme Aktif. Çıkmak için grafik penceresini kapatın.');

while runLoop && ishandle(hFig)
    % Veri Çek
    [data, valid] = rx();
    
    if valid
        % İşleme (Sinyal Gücü ve FFT)
        data_len = length(data);
        power_db = 10*log10(mean(abs(data).^2)); % Ortalama güç
        
        fft_data = fftshift(fft(data));
        fft_db = 10*log10(abs(fft_data).^2 / data_len);
        
        % 1. Grafiği Güncelle (Spektrum)
        set(hLine1, 'XData', f_axis/1e6, 'YData', fft_db);
        
        % 2. Grafiği Güncelle (Zaman Serisi)
        addpoints(hLine2, counter, power_db);
        
        % Grafiği kaydır (Sonsuza gitmesin diye son 200 örneği tutar gibi yapabiliriz ama şimdilik kalsın)
        if counter > 200
             hAx2.XLim = [counter-200 counter];
        end
        counter = counter + 1;
        
        % ALARM MEKANİZMASI
        if power_db > threshold
            % KIRMIZI ALARM
            set(hStatus, 'String', '!!! TESPİT !!!', 'BackgroundColor', 'r', 'ForegroundColor', 'w');
            
            % Log Dosyasına Yaz
            fprintf(logFile, '%s -> TESPİT: %.2f dB\n', datestr(now, 'HH:MM:SS'), power_db);
            fprintf('ALARM: %.2f dB\n', power_db); % Konsola da bas
        else
            % YEŞİL (NORMAL)
            set(hStatus, 'String', 'TARANIYOR...', 'BackgroundColor', 'g', 'ForegroundColor', 'k');
        end
        
        drawnow limitrate; % Arayüzü dondurmadan çiz
    end
end

% Temizlik
fclose(logFile);
release(rx);
disp('Sistem kapatıldı.');