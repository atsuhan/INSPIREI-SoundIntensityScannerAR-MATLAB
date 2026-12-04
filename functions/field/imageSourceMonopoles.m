function [imgPos, imgAmp] = imageSourceMonopoles(srcPos, srcAmp, roomSize, roomOrigin, reflCoef, maxOrder)
% imageSourceMonopoles  矩形室（シューボックス）の鏡像音源をモノポール列として展開
%
%   [imgPos, imgAmp] = imageSourceMonopoles(srcPos, srcAmp, roomSize, roomOrigin, reflCoef, maxOrder)
%
%   入力:
%       srcPos     - 実音源位置 [3 x S] [m]（グローバル座標）
%       srcAmp     - 実音源の複素振幅 [1 x S]
%       roomSize   - 室の寸法 [Lx Ly Lz] [m]（全て > 0）
%       roomOrigin - 室の最小隅の座標 [3 x 1] [m]（室は roomOrigin から roomSize の範囲）
%       reflCoef   - 壁の反射係数（実数、0 <= reflCoef < 1。全6面で同一）
%       maxOrder   - 鏡像の最大次数（各軸の鏡像インデックスの絶対値の上限）
%
%   出力:
%       imgPos - 実音源＋鏡像音源の位置 [3 x (S * (2*maxOrder+1)^3 * 8 相当)] [m]
%       imgAmp - 対応する複素振幅 [1 x 同数]
%
%   方法（Allen-Berkley の鏡像法、周波数領域の定常版）:
%       1軸ごとに、音源の鏡像は
%           x_img = (-1)^p * x_src + (n*Lx + ((1 - (-1)^p)/2) * Lx) ... の形で与えられるが、
%       本実装は等価で読みやすい次の形を使う:
%           各軸で p in {0, 1}（鏡像の偶奇）と n in {-maxOrder..maxOrder} を取り、
%           座標は  q = p ? (2*wallMin - x) : x  を n*L だけ平行移動したもの、
%           反射回数は |2n + p| とし、振幅に reflCoef^(反射回数) を掛ける。
%       これを3軸独立に組み合わせる。周波数領域では鏡像ごとに
%       自由空間グリーン関数を足し合わせればよいので、
%       synthMonopoleField に imgPos/imgAmp をそのまま渡せる。
%
%   注意:
%       - 周波数独立の実数反射係数という単純化を置いている（剛壁に近い近似で、
%         実際の壁の周波数依存・位相変化・散乱は含まない）。
%       - 本リポジトリではロバスト性確認の条件としてのみ使う。主条件は自由音場。
%       - 音源・鏡像が評価点と一致しないよう、音源は評価領域の外に置くこと。
%
%   出典:
%       - J.B. Allen and D.A. Berkley, "Image method for efficiently
%         simulating small-room acoustics", J. Acoust. Soc. Am. 65(4),
%         pp. 943-950, 1979.

    assert(size(srcPos, 1) == 3, 'imageSourceMonopoles: srcPos は [3 x S] で指定してください');
    srcAmp = srcAmp(:).';
    assert(numel(srcAmp) == size(srcPos, 2), ...
        'imageSourceMonopoles: srcAmp の要素数が srcPos の列数と一致しません');
    roomSize = roomSize(:);
    roomOrigin = roomOrigin(:);
    assert(numel(roomSize) == 3 && all(roomSize > 0), ...
        'imageSourceMonopoles: roomSize は正の [Lx Ly Lz] で指定してください');
    assert(numel(roomOrigin) == 3, 'imageSourceMonopoles: roomOrigin は [3 x 1] で指定してください');
    assert(isscalar(reflCoef) && reflCoef >= 0 && reflCoef < 1, ...
        'imageSourceMonopoles: reflCoef は [0,1) で指定してください');
    assert(isscalar(maxOrder) && maxOrder >= 0 && maxOrder == round(maxOrder), ...
        'imageSourceMonopoles: maxOrder は 0 以上の整数で指定してください');

    orders = -maxOrder:maxOrder;
    nSrc = size(srcPos, 2);

    imgPos = [];
    imgAmp = [];

    for s = 1:nSrc
        for px = 0:1
            for nx = orders
                [xCoord, rx] = mirrorAxis(srcPos(1, s), roomOrigin(1), roomSize(1), px, nx);
                for py = 0:1
                    for ny = orders
                        [yCoord, ry] = mirrorAxis(srcPos(2, s), roomOrigin(2), roomSize(2), py, ny);
                        for pz = 0:1
                            for nz = orders
                                [zCoord, rz] = mirrorAxis(srcPos(3, s), roomOrigin(3), roomSize(3), pz, nz);
                                nRefl = rx + ry + rz;
                                amp = srcAmp(s) * reflCoef ^ nRefl;
                                imgPos = [imgPos, [xCoord; yCoord; zCoord]]; %#ok<AGROW>
                                imgAmp = [imgAmp, amp];                      %#ok<AGROW>
                            end
                        end
                    end
                end
            end
        end
    end
end

function [coord, nRefl] = mirrorAxis(srcCoord, originCoord, lengthCoord, parity, shiftIdx)
% 1軸分の鏡像座標と反射回数
    if parity == 0
        base = srcCoord;
    else
        base = 2 * originCoord - srcCoord;   % 最小側の壁での鏡映
    end
    coord = base + shiftIdx * lengthCoord;
    nRefl = abs(2 * shiftIdx + parity);
end
