function [pressure, gradient] = predictFieldKrr(model, evalPos)
% predictFieldKrr  estimateFieldKrr のモデルから任意点の複素音圧と勾配を評価
%
%   pressure = predictFieldKrr(model, evalPos)
%   [pressure, gradient] = predictFieldKrr(model, evalPos)
%
%   入力:
%       model   - estimateFieldKrr の出力
%       evalPos - 評価点 [3 x M] [m]
%
%   出力:
%       pressure - 推定複素音圧 [M x 1]（micPressure と同じ単位）
%       gradient - 推定複素音圧勾配 [3 x M]（単位 [Pa/m] 相当）
%
%   推定式:
%       p(r)      = scale * sum_n alpha_n * kappa(r, r_n)
%       grad p(r) = scale * sum_n alpha_n * grad_r kappa(r, r_n)
%       kappa は Helmholtz 方程式を厳密に満たすので、この p も厳密に満たす。
%       勾配は解析的に得られるため、粒子速度・インテンシティを
%       数値微分なしで計算できる（calcIntensityFromField.m）。

    assert(size(evalPos, 1) == 3, 'predictFieldKrr: evalPos は [3 x M] で指定してください');

    if nargout > 1
        [kernelMat, kernelGrad] = kernelHelmholtz3d(evalPos, model.micPos, model.waveNumber);
    else
        kernelMat = kernelHelmholtz3d(evalPos, model.micPos, model.waveNumber);
    end

    pressure = model.scale * (kernelMat * model.coeff);

    if nargout > 1
        nEval = size(evalPos, 2);
        gradient = zeros(3, nEval);
        for axis = 1:3
            gradAxis = reshape(kernelGrad(axis, :, :), nEval, size(model.micPos, 2));
            gradient(axis, :) = (model.scale * (gradAxis * model.coeff)).';
        end
    end
end
