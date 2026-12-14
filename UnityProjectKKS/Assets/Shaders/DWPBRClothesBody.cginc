// ============================================================================
// DWPBR · 衣服 / 用品类的像素着色主体
// Clothes、ClothesAlpha、Accessory 三个着色器共用这份代码，只有渲染状态不同
// ============================================================================
#ifndef DWPBR_CLOTHES_BODY_INCLUDED
#define DWPBR_CLOTHES_BODY_INCLUDED

#include "DWPBRCommon.cginc"

// 这几个贴图只有布料/饰品会用到，声明在本文件里（省下公共库的 sampler 槽位）
sampler2D _AlphaMask;
sampler2D _MetallicGlossMap;
sampler2D _EmissionMap;

// 把主贴图 / 参数摊成一份表面数据
void dwClothesSurface(dwV2F i, out dwSurface s, out half alpha, out half3 emis)
{
    half4 tex = tex2D(_MainTex, i.uv.xy);

    half maskA = lerp(1.0, tex2D(_AlphaMask, i.uv.zw).r, saturate(_UseAlphaMask));
    alpha = tex.a * _Color.a * _Alpha * maskA;
    if (_UseCutoff > 0.5) clip(alpha - _Cutoff);

    half4 mg = tex2D(_MetallicGlossMap, i.uv.xy);
    half metal  = lerp(_Metallic, mg.r, saturate(_UseMetallicMap));
    half smooth = lerp(_Smoothness, mg.a, saturate(_UseMetallicMap));

    s.albedo = tex.rgb * _Color.rgb;
    s.N      = dwNormal(i);
    s.V      = normalize(_WorldSpaceCameraPos - i.wP);
    s.rough  = max(1.0 - smooth, 0.03);
    s.metal  = saturate(metal);
    s.F0     = lerp(half3(_Reflectivity, _Reflectivity, _Reflectivity), s.albedo, s.metal) * _SpecTint.rgb;
    s.occ    = dwOcclusion(i);

    emis = tex2D(_EmissionMap, i.uv.xy).rgb * _EmissionColor.rgb * _EmissionStrength;
}

half4 dwFragClothes(dwV2F i) : SV_Target
{
    dwSurface s;
    half alpha;
    half3 emis;
    dwClothesSurface(i, s, alpha, emis);

    half3 L          = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten      = dwShadow(i);
    half3 lightColor = _LightColor0.rgb;

    half3 col = dwDirect(s, L, lightColor, atten);
    col += dwAmbientDiffuse(s.albedo, s.N, s.metal, s.occ);
    col += dwEnvSpecular(s.N, s.V, s.F0, s.rough, s.occ);
    col += dwSheen(s.N, s.V, L, atten, lightColor);
    col += dwMatcap(s.N, s.V) * s.albedo;
    col += dwRim(s.N, s.V);
    col += emis;
    col += s.albedo * _Brightness;

    return half4(col, alpha);
}

// 附加光通道：只叠直接光，间接光/环境光在主光通道已经算过
half4 dwFragClothesAdd(dwV2F i) : SV_Target
{
    dwSurface s;
    half alpha;
    half3 emis;
    dwClothesSurface(i, s, alpha, emis);

    half3 L     = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);

    half3 col = dwDirect(s, L, _LightColor0.rgb, atten);
    return half4(col, 0.0);
}

// 投影通道在 DWPBRShadowCaster.cginc 里（不依赖 AutoLight）

#endif // DWPBR_CLOTHES_BODY_INCLUDED
