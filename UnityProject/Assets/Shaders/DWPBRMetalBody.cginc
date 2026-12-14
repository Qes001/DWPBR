// ============================================================================
// DWPBR · 金属
//
// 金属和布料/皮肤的差别就两条：
//   1. 没有漫反射，F0 直接等于反照率（带 _SpecTint 染色）；
//   2. 环境反射占画面的一半以上 —— KK 没有反射探针，所以给了 Cube 通道，
//      没挂 Cube 时用场景 SH 兜底（亮度会低一些，但方向感在）。
// 拉丝金属用各向异性 GGX，切线 = 网格切线。
// ============================================================================
#ifndef DWPBR_METAL_BODY_INCLUDED
#define DWPBR_METAL_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _MetallicGlossMap;
sampler2D _EmissionMap;

half _BrushedStrength;
half4 _ReflectionTint;

half4 dwFragMetal(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);

    half alpha = tex.a * _Color.a * _Alpha;
    if (_UseCutoff > 0.5) clip(alpha - _Cutoff);

    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);

    half4 mg = tex2D(_MetallicGlossMap, i.uv.xy);
    half metal  = saturate(lerp(_Metallic, mg.r, saturate(_UseMetallicMap)));
    half smooth = lerp(_Smoothness, mg.a, saturate(_UseMetallicMap));

    half3 albedo = tex.rgb * _Color.rgb;

    dwSurface s;
    s.albedo = albedo;
    s.N      = N;
    s.V      = V;
    s.rough  = max(1.0 - smooth, 0.02);
    s.metal  = metal;
    s.F0     = lerp(half3(_Reflectivity, _Reflectivity, _Reflectivity), albedo, metal) * _SpecTint.rgb;
    s.occ    = dwOcclusion(i);

    half3 L     = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);
    half3 lightColor = _LightColor0.rgb;

    half3 direct;
    if (_BrushedStrength > 0.001)
        direct = dwDirectAniso(s, normalize(i.wT), L, lightColor, atten, _BrushedStrength);
    else
        direct = dwDirect(s, L, lightColor, atten);

    half3 col = direct;
    col += dwAmbientDiffuse(albedo, N, metal, s.occ);
    // 金属没有漫反射，画面里几乎全靠环境；KK 又没反射探针，所以这里把假天空加权
    col += dwEnvSpecular(N, V, s.F0, s.rough, s.occ) * _ReflectionTint.rgb * 1.8;
    col += dwMatcap(N, V) * s.F0;
    col += dwRim(N, V);
    col += tex2D(_EmissionMap, i.uv.xy).rgb * _EmissionColor.rgb * _EmissionStrength;
    col += albedo * _Brightness * (1.0 - metal);

    return half4(col, alpha);
}

half4 dwFragMetalAdd(dwV2F i) : SV_Target
{
    half4 tex = tex2D(_MainTex, i.uv.xy);
    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);
    half3 L = normalize(UnityWorldSpaceLightDir(i.wP));

    half4 mg = tex2D(_MetallicGlossMap, i.uv.xy);
    half metal  = saturate(lerp(_Metallic, mg.r, saturate(_UseMetallicMap)));
    half smooth = lerp(_Smoothness, mg.a, saturate(_UseMetallicMap));
    half3 albedo = tex.rgb * _Color.rgb;

    dwSurface s;
    s.albedo = albedo;
    s.N = N;
    s.V = V;
    s.rough = max(1.0 - smooth, 0.02);
    s.metal = metal;
    s.F0 = lerp(half3(_Reflectivity, _Reflectivity, _Reflectivity), albedo, metal) * _SpecTint.rgb;
    s.occ = 1.0;

    half3 direct;
    if (_BrushedStrength > 0.001)
        direct = dwDirectAniso(s, normalize(i.wT), L, _LightColor0.rgb, dwShadow(i), _BrushedStrength);
    else
        direct = dwDirect(s, L, _LightColor0.rgb, dwShadow(i));

    return half4(direct, 0.0);
}

// 投影通道在 DWPBRShadowCaster.cginc 里（不依赖 AutoLight）

#endif // DWPBR_METAL_BODY_INCLUDED
