function capsulePos = sphericalArrayLayout(nCapsule, arrayRadius)
% sphericalArrayLayout  球面マイクアレイのカプセル配置（単一アレイのローカル座標）
%
%   capsulePos = sphericalArrayLayout(nCapsule, arrayRadius)
%
%   入力:
%       nCapsule    - カプセル数 Q（>= 1）
%       arrayRadius - アレイ半径 [m]（> 0）
%
%   出力:
%       capsulePos - カプセル位置 [3 x Q] [m]（アレイ中心を原点とするローカル座標）
%
%   配置の規約:
%       - Q = 4: 正四面体（A-format）。実機の1次アンビソニックスマイクと同じ。
%           方向 (1,1,1), (1,-1,-1), (-1,1,-1), (-1,-1,1) を正規化したもの。
%       - Q >= 5: 球面フィボナッチ（黄金角）配置。
%           z_q = 1 - (2q+1)/Q,  phi_q = q * 2*pi*(1 - 1/goldenRatio)
%         ほぼ一様な球面配置で、決定的（乱数を使わない）。
%
%   近似であることの明示:
%       Miotello et al.（arXiv:2407.18732）は Q = {4, 9, 16, 25} を
%       それぞれ1〜4次の球面調和展開に必要な最小点数 (N+1)^2 として用いている。
%       本関数の Q >= 5 はフィボナッチ配置であり、厳密な球面 t-design
%       （球面調和関数の直交性を離散で厳密に保つ配置）ではない。
%       本リポジトリの比較では球面調和展開を経由せず、カプセルの生音圧を
%       そのままカーネル補間に与えるため、t-design であることは必須ではない
%       （直交性を使わない）。ただし文献値との厳密な一致は期待できない。
%
%   出典:
%       - A. Miotello et al., "A Physics-Informed Neural Network-Based
%         Approach for the Spatial Upsampling of Spherical Microphone
%         Arrays", arXiv:2407.18732, 2024-07-26（Q = (N+1)^2 の対応）。
%       - R. Swinbank and R.J. Purser, "Fibonacci grids", Q.J.R. Meteorol.
%         Soc., vol. 132, pp. 1769-1793, 2006（球面フィボナッチ配置）。

    assert(isscalar(nCapsule) && nCapsule >= 1 && nCapsule == round(nCapsule), ...
        'sphericalArrayLayout: nCapsule は 1 以上の整数で指定してください');
    assert(isscalar(arrayRadius) && arrayRadius > 0, ...
        'sphericalArrayLayout: arrayRadius は正のスカラーで指定してください');

    if nCapsule == 4
        dirs = [ 1  1 -1 -1
                 1 -1  1 -1
                 1 -1 -1  1 ];
        capsulePos = arrayRadius * dirs / sqrt(3);
        return;
    end

    if nCapsule == 1
        capsulePos = [0; 0; 0];
        return;
    end

    goldenRatio = (1 + sqrt(5)) / 2;
    q = (0:nCapsule - 1).';
    zCoord = 1 - (2 * q + 1) / nCapsule;
    radial = sqrt(max(0, 1 - zCoord .^ 2));
    phi = q * 2 * pi * (1 - 1 / goldenRatio);

    capsulePos = arrayRadius * [ (radial .* cos(phi)).'
                                 (radial .* sin(phi)).'
                                 zCoord.' ];
end
