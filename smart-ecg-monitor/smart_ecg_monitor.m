%% Smart ECG Heartbeat Monitor, Anomaly Detector & Heartbeat Audio
% Signal Processing Course Project
clear; clc; close all;
rng(42); 


fs = 360;              
duration = 10;           
t = 0:1/fs:duration-1/fs;
true_bpm = 78;
rr_true = 60 / true_bpm;

%% 2. توليد إشارة ECG
ecg_clean = zeros(size(t));
beat_times = 0.5 : rr_true : (duration - 0.3);

for tb = beat_times
    dt = t - tb;
    P =  0.12 * exp(-((dt + 0.16)/0.025).^2);
    Q = -0.15 * exp(-((dt + 0.035)/0.010).^2);
    R =  1.20 * exp(-(dt/0.012).^2);
    S = -0.25 * exp(-((dt - 0.035)/0.010).^2);
    T =  0.30 * exp(-((dt - 0.22)/0.045).^2);
    ecg_clean = ecg_clean + P + Q + R + S + T;
end

%% 3.(Noise Simulation)
powerline_noise = 0.25 * sin(2*pi*50*t);   
baseline_wander = 0.40 * sin(2*pi*0.3*t); 
random_noise    = 0.08 * randn(size(t));   

ecg_noisy = ecg_clean + powerline_noise + baseline_wander + random_noise;

%% 4(Digital Filtering)

[b_notch, a_notch] = butter(2, [48 52]/(fs/2), 'stop');
ecg_step1 = filtfilt(b_notch, a_notch, ecg_noisy);


[b_hp, a_hp] = butter(2, 0.5/(fs/2), 'high');
ecg_step2 = filtfilt(b_hp, a_hp, ecg_step1);


[b_lp, a_lp] = butter(4, 40/(fs/2), 'low');
ecg_filt = filtfilt(b_lp, a_lp, ecg_step2);

%% 5. اكتشاف النبضات
threshold = 0.5 * max(ecg_filt);
[peaks, locs] = findpeaks(ecg_filt, t, ...
    'MinPeakHeight', threshold, ...
    'MinPeakDistance', 0.4);

rr_intervals = diff(locs);
measured_bpm = 60 / mean(rr_intervals);

%% 6. تحليل الحالة وإصدار التنبيه
if measured_bpm < 60
    status = 'ALERT: Low Heart Rate (Bradycardia)';
    is_alert = true;
elseif measured_bpm > 100
    status = 'ALERT: High Heart Rate (Tachycardia)';
    is_alert = true;
else
    status = 'NORMAL Heart Rate';
    is_alert = false;
end

%(SNR)
snr_before = 10 * log10(sum(ecg_clean.^2) / sum((ecg_noisy - ecg_clean).^2));
snr_after  = 10 * log10(sum(ecg_clean.^2) / sum((ecg_filt  - ecg_clean).^2));

%% 7. توليد صوت ضربات قلب واقعي (Lub-Dub) متزامن مع R-Peaks
fs_audio = 8000;
heartbeat_audio = zeros(1, round(duration * fs_audio));


t_lub = 0:1/fs_audio:0.12;
lub = 0.90 * sin(2*pi*55*t_lub)  .* exp(-((t_lub - 0.035)/0.022).^2) + ...
      0.35 * sin(2*pi*90*t_lub)  .* exp(-((t_lub - 0.035)/0.015).^2);


t_dub = 0:1/fs_audio:0.10;
dub = 0.65 * sin(2*pi*80*t_dub)  .* exp(-((t_dub - 0.030)/0.018).^2) + ...
      0.25 * sin(2*pi*125*t_dub) .* exp(-((t_dub - 0.030)/0.012).^2);


s2_delay = min(0.28, 0.38 * mean(rr_intervals));

for i = 1:length(locs)
  
    idx1 = round(locs(i) * fs_audio) + 1;
    end1 = idx1 + length(lub) - 1;
    if idx1 >= 1 && end1 <= length(heartbeat_audio)
        heartbeat_audio(idx1:end1) = heartbeat_audio(idx1:end1) + lub;
    end

    
    idx2 = round((locs(i) + s2_delay) * fs_audio) + 1;
    end2 = idx2 + length(dub) - 1;
    if idx2 >= 1 && end2 <= length(heartbeat_audio)
        heartbeat_audio(idx2:end2) = heartbeat_audio(idx2:end2) + dub;
    end
end


if is_alert
    t_beep = 0:1/fs_audio:0.15;
    beep_tone = 0.45 * sin(2*pi*880*t_beep) .* hanning(length(t_beep))';
    silence   = zeros(1, round(0.10 * fs_audio));
    alert_sig = [beep_tone, silence, beep_tone];
    heartbeat_audio = [heartbeat_audio, alert_sig];
end


heartbeat_audio = heartbeat_audio / (max(abs(heartbeat_audio)) + eps) * 0.9;
audiowrite('heartbeat_sound.wav', heartbeat_audio, fs_audio);

%% 8. طباعة التقرير في Command Window
fprintf('========== SMART ECG MONITOR REPORT ==========\n');
fprintf('Detected Beats      : %d beats in %d seconds\n', length(peaks), duration);
fprintf('Average RR Interval : %.3f seconds\n', mean(rr_intervals));
fprintf('Measured Heart Rate : %.1f BPM\n', measured_bpm);
fprintf('SNR Before Filter   : %.2f dB\n', snr_before);
fprintf('SNR After Filter    : %.2f dB\n', snr_after);
fprintf('Status              : %s\n', status);
fprintf('Audio Saved         : heartbeat_sound.wav\n');
fprintf('==============================================\n');

%% 9.   رسومات توضيحية
figure('Name', 'Smart ECG Heartbeat Monitor', 'Color', 'w', 'Position', [100 100 1000 720]);

subplot(4,1,1);
plot(t, ecg_clean, 'b', 'LineWidth', 1.2);
title('1. Clean Reference ECG Signal');
ylabel('Amplitude'); grid on; xlim([0 duration]);

subplot(4,1,2);
plot(t, ecg_noisy, 'Color', [0.85 0.33 0.1], 'LineWidth', 0.9);
title('2. Noisy ECG (50Hz Powerline + Baseline Wander + Random Noise)');
ylabel('Amplitude'); grid on; xlim([0 duration]);

subplot(4,1,3);
plot(t, ecg_filt, 'Color', [0 0.5 0.2], 'LineWidth', 1.2); hold on;
plot(locs, peaks, 'rv', 'MarkerFaceColor', 'r', 'MarkerSize', 6);
title(sprintf('3. Filtered ECG & Detected R-Peaks | HR = %.1f BPM (%s)', measured_bpm, status));
ylabel('Amplitude'); xlabel('Time (s)');
legend('Filtered ECG', 'Detected R-Peaks', 'Location', 'northeast');
grid on; xlim([0 duration]);

N = length(t);
f = (0:floor(N/2)-1) * (fs/N);
Y_noisy = abs(fft(ecg_noisy)) / N;
Y_filt  = abs(fft(ecg_filt))  / N;

subplot(4,1,4);
plot(f, Y_noisy(1:floor(N/2)), 'Color', [0.85 0.33 0.1], 'LineWidth', 1.0); hold on;
plot(f, Y_filt(1:floor(N/2)),  'Color', [0 0.5 0.2],    'LineWidth', 1.2);
title('4. Frequency Spectrum (FFT) - Before vs. After Filtering');
xlabel('Frequency (Hz)'); ylabel('Magnitude');
legend('Noisy Spectrum (note 50Hz spike)', 'Filtered Spectrum');
xlim([0 80]); grid on;

%% 10. حفظ الصورة وتشغيل الصوت
saveas(gcf, 'ecg_results.png');
try
    sound(heartbeat_audio, fs_audio);
catch
    disp('Open heartbeat_sound.wav to play the generated heartbeat audio.');
end