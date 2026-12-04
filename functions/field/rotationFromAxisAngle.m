function rotMat = rotationFromAxisAngle(axisVec, angleRad)
% rotationFromAxisAngle  軸と角度から回転行列を作る（Rodrigues の回転公式）
%
%   rotMat = rotationFromAxisAngle(axisVec, angleRad)
%
%   入力:
%       axisVec  - 回転軸 [3 x 1]（長さは任意。内部で正規化する。零ベクトルは不可）
%       angleRad - 回転角 [rad]（右ねじ、軸の向きに右手系）
%
%   出力:
%       rotMat   - 回転行列 [3 x 3]（直交、det = +1）
%
%   式（Rodrigues）:
%       k = axisVec / |axisVec|,  K = [0 -kz ky; kz 0 -kx; -ky kx 0]
%       R = I + sin(theta) * K + (1 - cos(theta)) * K^2
%
%   規約: **能動回転**（ベクトルを回す）。R * v が回転後のベクトル。
%       Aerospace Toolbox の `quatrotate` は受動回転（この行列の転置に相当）なので
%       混ぜないこと。旧系統 `functions/transform/applyRotation.m` は
%       Toolbox の有無で向きが逆になる不整合を持つ（Issue #36）。
%       新層（functions/field、functions/stream）は本関数の能動回転で統一する。
%
%   Toolbox 非依存（sin / cos のみ）。

    axisVec = axisVec(:);
    assert(numel(axisVec) == 3, 'rotationFromAxisAngle: axisVec は [3 x 1] で指定してください');
    axisNorm = norm(axisVec);
    assert(axisNorm > 0, 'rotationFromAxisAngle: axisVec が零ベクトルです');
    assert(isscalar(angleRad), 'rotationFromAxisAngle: angleRad はスカラーで指定してください');

    k = axisVec / axisNorm;
    crossMat = [    0   -k(3)   k(2)
                  k(3)     0   -k(1)
                 -k(2)   k(1)     0 ];

    rotMat = eye(3) + sin(angleRad) * crossMat + (1 - cos(angleRad)) * (crossMat * crossMat);
end
