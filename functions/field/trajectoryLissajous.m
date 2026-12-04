function [centerPos, rotMat] = trajectoryLissajous(nSnapshot, amplitude, freqRatio, rotateArray)
% trajectoryLissajous  3次元リサージュ軌道のスナップショット位置と姿勢
%
%   centerPos = trajectoryLissajous(nSnapshot, amplitude)
%   [centerPos, rotMat] = trajectoryLissajous(nSnapshot, amplitude, freqRatio, rotateArray)
%
%   入力:
%       nSnapshot   - スナップショット数 T（>= 1）
%       amplitude   - 軌道の振幅 a [m]（> 0）。各軸で [-a, a] に収まる
%       freqRatio   - 各軸の周波数比 [1 x 3]（省略時 [2 3 5]）。
%                     互いに素な整数にすると空間被覆が広くなる
%       rotateArray - true でアレイを軌道に沿って回転させる（省略時 false）
%
%   出力:
%       centerPos - アレイ中心位置 [3 x T] [m]
%       rotMat    - 各スナップショットの回転行列 [3 x 3 x T]
%                   rotateArray=false なら全て単位行列
%
%   軌道の定義:
%       s_t = (t-1)/T,  t = 1..T
%       x = a*sin(2*pi*freqRatio(1)*s)
%       y = a*sin(2*pi*freqRatio(2)*s)
%       z = a*sin(2*pi*freqRatio(3)*s)
%       s=0 で原点を通るため、T=1 のとき centerPos = [0;0;0] となり、
%       静止アレイ（原点）と厳密に一致する。これを比較の基準点に使う。
%
%   姿勢（rotateArray=true）:
%       z 軸まわりに 2*pi*s、y 軸まわりに pi*s 回転させる
%       （軌道に沿って向きが連続的に変わる状況の模擬）。
%       R(s) = Rz(2*pi*s) * Ry(pi*s)
%       回転は「カプセルがどこに来るか」だけを変える。生音圧を直接
%       カーネル補間に与える定式化では、回転は球面調和展開を経由しないので
%       追加の未知量にならない（docs/specs の考察を参照）。
%
%   準静的仮定（Katzberg et al., JASA 141(5), 2017）:
%       各スナップショットを同一音場の瞬時標本として扱えるのは、
%       マイク速度が音速に比べて十分小さい場合に限る。
%       本関数は幾何だけを返すので速度は含まないが、呼び出し側で
%       軌道長・スナップショット間隔から速度とマッハ数を計算して記録すること
%       （projects/2026_fieldreco_order_vs_motion/runExperiment.m が行う）。
%
%   出典:
%       - N. Katzberg, R. Mazur, M. Maass, P. Koch, A. Mertins,
%         "Sound-field measurement with moving microphones",
%         J. Acoust. Soc. Am. 141(5), pp. 3220-3235, 2017.
%         https://pmc.ncbi.nlm.nih.gov/articles/PMC5433932/
%         （任意軌道・リサージュ図形・準静的仮定）

    assert(isscalar(nSnapshot) && nSnapshot >= 1 && nSnapshot == round(nSnapshot), ...
        'trajectoryLissajous: nSnapshot は 1 以上の整数で指定してください');
    assert(isscalar(amplitude) && amplitude > 0, ...
        'trajectoryLissajous: amplitude は正のスカラーで指定してください');

    if nargin < 3 || isempty(freqRatio)
        freqRatio = [2 3 5];
    end
    if nargin < 4 || isempty(rotateArray)
        rotateArray = false;
    end
    assert(numel(freqRatio) == 3, 'trajectoryLissajous: freqRatio は [1 x 3] で指定してください');

    s = (0:nSnapshot - 1) / nSnapshot;   % [1 x T]

    centerPos = amplitude * [ sin(2 * pi * freqRatio(1) * s)
                              sin(2 * pi * freqRatio(2) * s)
                              sin(2 * pi * freqRatio(3) * s) ];

    if nargout < 2
        return;
    end

    rotMat = zeros(3, 3, nSnapshot);
    for t = 1:nSnapshot
        if ~rotateArray
            rotMat(:, :, t) = eye(3);
            continue;
        end
        yawAngle = 2 * pi * s(t);
        pitchAngle = pi * s(t);
        rotZ = [ cos(yawAngle) -sin(yawAngle) 0
                 sin(yawAngle)  cos(yawAngle) 0
                 0              0             1 ];
        rotY = [ cos(pitchAngle) 0 sin(pitchAngle)
                 0               1 0
                -sin(pitchAngle) 0 cos(pitchAngle) ];
        rotMat(:, :, t) = rotZ * rotY;
    end
end
