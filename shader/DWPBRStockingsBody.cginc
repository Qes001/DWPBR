// ============================================================================
// DWPBR · 丝袜
//
// 半透明织物的关键不是「一个 alpha」，而是「光学厚度」：
//   纱线越厚 / 视线越掠射 / 贴图 alpha 越实 → 透过来的光越少。
//   用 Beer-Lambert（exp(-density * thickness * remain)）算透过率，
//   再自己抓背景合成，这样薄处能看见皮肤颜色，边缘不会发灰。
// 还额外接了 _TearMaskTex 钩子，撕破的洞可以直接挖（配合 StockingTear）。
// ============================================================================
#ifndef DWPBR_STOCKINGS_BODY_INCLUDED
#define DWPBR_STOCKINGS_BODY_INCLUDED

#include "DWPBRCommon.cginc"

sampler2D _DWPBRBackground;
float4 _DWPBRBackground_TexelSize;

sampler2D _TearMaskTex;
half _TearMaskOn;
half _TexAlpha;
half _ColorAlpha;
half _Solidness;
half _ThicknessBase;
half _ThicknessGain;
half _Density;
half _GrazingClamp;
half _OpacityBias;
half _MaxOpacity;
half _EdgeDarken;
half _EdgePower;
half _CutTexAlpha;
half _CutTexLumaLow;
half _CutTexLumaHigh;

half4 dwFragStockings(dwV2F i) : SV_Target
{
    half4 albedoTex = tex2D(_MainTex, i.uv.xy);

    // 空白区域剔除：贴图没内容的像素直接不产生
    half luma = dot(albedoTex.rgb, half3(0.299, 0.587, 0.114));
    clip(min(min(albedoTex.a - _CutTexAlpha, luma - _CutTexLumaLow), _CutTexLumaHigh - luma));

    half3 N = dwNormal(i);
    half3 V = normalize(_WorldSpaceCameraPos - i.wP);
    half3 L = normalize(UnityWorldSpaceLightDir(i.wP));
    half  atten = dwShadow(i);
    half3 lightColor = _LightColor0.rgb;

    half NdotV = saturate(dot(N, V));

    // ---- 光学厚度：正视最薄，掠射变厚 ----
    half cosv    = max(NdotV, max(_GrazingClamp, 0.02));
    half grazing = saturate(pow(1.0 - cosv, max(_EdgePower, 0.3)) * _ThicknessGain);
    half thickness = max(_ThicknessBase, 0.0) + grazing;

    // ---- 纱线剩余量：贴图 alpha × 破洞遮罩 ----
    half holeMask = lerp(1.0, tex2D(_TearMaskTex, i.uv.zw).r, saturate(_TearMaskOn));
    half remain = lerp(1.0, albedoTex.a, saturate(_TexAlpha)) * holeMask;

    half transmittance = exp(-max(_Density, 0.0) * thickness * remain);
    half alpha = saturate(1.0 - transmittance + max(_OpacityBias, 0.0) * remain);
    alpha = min(alpha, max(_MaxOpacity, 0.0));
    alpha = lerp(alpha, 1.0, saturate(_Solidness));
    alpha = saturate(alpha * _Alpha * lerp(1.0, _Color.a, saturate(_ColorAlpha)));

    half3 albedo = albedoTex.rgb * _Color.rgb * lerp(1.0, 1.0 - _EdgeDarken, grazing);

    dwSurface s;
    s.albedo = albedo;
    s.N      = N;
    s.V      = V;
    s.rough  = max(1.0 - _Smoothness, 0.05);
    s.metal  = saturate(_Metallic);
    s.F0     = lerp(half3(_Reflectivity, _Reflectivity, _Reflectivity), albedo, s.metal) * _SpecTint.rgb;
    s.occ    = 1.0;

    half3 col = dwDirect(s, L, lightColor, atten);
    col += dwAmbientDiffuse(albedo, N, s.metal, 1.0);
    col += dwEnvSpecular(N, V, s.F0, s.rough, 1.0);
    col += dwSheen(N, V, L, atten, lightColor);
    col += albedo * _Brightness;

    // ---- 背景合成（丝袜下面就是皮肤，必须从 GrabPass 拿）----
    half3 bg = tex2D(_DWPBRBackground, dwScreenUV(i)).rgb;
    half3 outc = lerp(bg, col, alpha);

    return half4(outc, 1.0);
}

#endif // DWPBR_STOCKINGS_BODY_INCLUDED
