function verifyCrossSpectrumWithCpsd()
% verifyCrossSpectrumWithCpsd  MATLAB Signal Processing Toolbox との独立照合
%
%   startup; addpath('tests'); verifyCrossSpectrumWithCpsd

    fs = 16000;
    rho = 1.2041;
    c = 343.2;
    micInterval = 0.05;
    f0 = 500;
    band = [300, 750];
    t = (0:892)' / fs;
    % 位相差で符号を、DCと傾きでセグメントごとの平均除去を検証する。
    p1 = sin(2 * pi * f0 * t) + 0.2 + 50 * t;
    p2 = sin(2 * pi * f0 * (t - micInterval / c)) - 0.4 - 30 * t;
    cases = [128, 0.50; 127, 0.25];
    tolerance = 1e-12;

    for i = 1:size(cases, 1)
        nfft = cases(i, 1);
        overlapRatio = cases(i, 2);
        hop = round(nfft * (1 - overlapRatio));
        starts = 1:hop:(numel(p1) - nfft + 1);
        indices = (0:nfft - 1)' + starts;
        p1Segments = p1(indices);
        p2Segments = p2(indices);
        p1Segments = p1Segments - mean(p1Segments, 1);
        p2Segments = p2Segments - mean(p2Segments, 1);

        % cpsd は X.*conj(Y) 規約。入力を逆にして SISAR の規約に合わせる。
        % 平均除去した各列を一窓として処理し、Welch 平均を列方向に取る。
        window = hann(nfft, 'periodic');
        [psd, referenceFreq] = cpsd(p2Segments, p1Segments, window, 0, nfft, fs);
        referencePower = mean(psd, 2) * (fs / nfft);

        opts = struct('nfft', nfft, 'overlapRatio', overlapRatio, 'c', c, 'band', band);
        result = calcIntensityPair(p1, p2, fs, micInterval, rho, opts);
        assert(isequal(size(result.freq), size(referenceFreq)), '周波数ビン数が一致しません');
        assert(max(abs(result.freq - referenceFreq)) <= 8 * eps(fs), ...
            '周波数軸が一致しません');

        spectrumError = max(abs(result.crossSpectrum - referencePower)) / max(abs(referencePower));
        assert(spectrumError < tolerance, 'クロススペクトルの相対誤差: %.6g', spectrumError);

        inBand = referenceFreq >= band(1) & referenceFreq <= band(2);
        referenceIntensity = sum(-imag(referencePower(inBand)) ./ ...
            (rho * 2 * pi * referenceFreq(inBand) * micInterval));
        assert(referenceIntensity > 0 && result.sign == 1, 'mic1→mic2 のインテンシティが正ではありません');
        intensityError = abs(result.intensity - referenceIntensity) / referenceIntensity;
        assert(intensityError < tolerance, '帯域積算インテンシティの相対誤差: %.6g', intensityError);

        fprintf('cpsd: nfft=%d, overlap=%.2f, spectrum=%.3g, intensity=%.3g (relative errors)\n', ...
            nfft, overlapRatio, spectrumError, intensityError);
    end
end
