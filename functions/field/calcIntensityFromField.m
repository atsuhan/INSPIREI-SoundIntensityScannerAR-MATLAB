function [intensityVec, particleVel] = calcIntensityFromField(pressure, gradient, angFreq, rho)
% calcIntensityFromField  複素音圧と勾配から時間平均音響インテンシティベクトル
%
%   [intensityVec, particleVel] = calcIntensityFromField(pressure, gradient, angFreq, rho)
%
%   入力:
%       pressure - 複素音圧（ピーク振幅フェーザ）[M x 1] [Pa]
%       gradient - 複素音圧勾配 [3 x M] [Pa/m]
%       angFreq  - 角周波数 omega = 2*pi*f [rad/s]（> 0）
%       rho      - 空気密度 [kg/m^3]（> 0）
%
%   出力:
%       intensityVec - 時間平均インテンシティベクトル [3 x M] [W/m^2]
%       particleVel  - 複素粒子速度 [3 x M] [m/s]
%
%   物理式・符号・規約:
%       時間規約 e^{+j*omega*t}（calcIntensityPair.m / synthMonopoleField.m と同じ）。
%       線形化 Euler 方程式 rho * du/dt = -grad p より、フェーザでは
%           u = -1/(j*omega*rho) * grad p
%       時間平均（能動）インテンシティは、ピーク振幅フェーザ表記で
%           I = (1/2) * Re{ p * conj(u) }
%       この I は音源から外向きに正（エネルギー伝搬方向）。
%
%       p-p 法（calcIntensityPair.m）との関係: p-p 法は u を
%       2点の音圧差で有限差分近似した特別な場合であり、
%       sin(k*dr)/(k*dr) のバイアスを持つ。本関数は解析的な勾配を使うため
%       そのバイアスを持たない（合成音場・再構成音場の評価用）。
%
%   出典:
%       - F.J. Fahy, "Sound Intensity", 2nd ed., E & FN Spon, 1995, Ch. 3.
%       - ISO 9614-1:1993.

    pressure = pressure(:);
    assert(size(gradient, 1) == 3, 'calcIntensityFromField: gradient は [3 x M] で指定してください');
    assert(size(gradient, 2) == numel(pressure), ...
        'calcIntensityFromField: pressure と gradient の点数が一致しません');
    assert(isscalar(angFreq) && angFreq > 0, ...
        'calcIntensityFromField: angFreq は正のスカラーで指定してください');
    assert(isscalar(rho) && rho > 0, ...
        'calcIntensityFromField: rho は正のスカラーで指定してください');

    particleVel = -gradient / (1i * angFreq * rho);
    intensityVec = 0.5 * real(repmat(pressure.', 3, 1) .* conj(particleVel));
end
