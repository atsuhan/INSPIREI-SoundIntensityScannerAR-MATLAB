function model = refitFieldKrr(model, regParam)
% refitFieldKrr  estimateFieldKrr のモデルを別の lambda で再フィットする
%
%   model = refitFieldKrr(model, regParam)
%
%   入力:
%       model    - estimateFieldKrr の出力（.eigVec / .eigVal / .target を使う）
%       regParam - 新しい正則化パラメータ lambda（> 0）
%
%   出力:
%       model    - .coeff と .regParam を更新したモデル
%
%   核行列の固有分解を使い回すので、固有分解をやり直さずに
%       alpha(lambda) = V * ( (V' * y) ./ (d + lambda) )
%   を再計算するだけで済む。lambda 掃引（oracle 比較や感度確認）に使う。

    assert(isstruct(model) && isfield(model, 'eigVec') && isfield(model, 'eigVal') ...
        && isfield(model, 'target'), ...
        'refitFieldKrr: estimateFieldKrr の出力を渡してください');
    assert(isscalar(regParam) && regParam > 0, ...
        'refitFieldKrr: regParam は正のスカラーで指定してください');

    model.regParam = regParam;
    model.coeff = model.eigVec * ((model.eigVec.' * model.target) ./ (model.eigVal + regParam));
end
