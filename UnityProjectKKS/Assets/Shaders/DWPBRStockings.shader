// ============================================================================
// DWPBRStockings · 丝袜（连裤袜 / 长筒袜 / 网袜 / 薄纱袖）
// 厚度吸收模型：薄处透出皮肤，边缘不会糊成灰；支持破洞遮罩
// ============================================================================
Shader "DWPBRStockings"
{
    Properties
    {
        _MainTex ("丝袜贴图 RGB / A", 2D) = "gray" {}
        _Color ("染色", Color) = (1,1,1,1)
        _BumpMap ("编织法线贴图", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _Alpha ("整体不透明度", Range(0,1)) = 0.95
        _TexAlpha ("使用贴图 Alpha", Range(0,1)) = 1
        _ColorAlpha ("使用染色 Alpha", Range(0,1)) = 1
        _Solidness ("实心程度", Range(0,1)) = 0.2

        _ThicknessBase ("厚度（正视）", Range(0,1)) = 0.35
        _ThicknessGain ("厚度（掠射增益）", Range(0,4)) = 0.8
        _Density ("吸收密度", Range(0,10)) = 2.6
        _GrazingClamp ("掠射下限", Range(0.02,1)) = 0.12
        _OpacityBias ("额外不透明度", Range(0,1)) = 0.05
        _MaxOpacity ("最大不透明度", Range(0,1)) = 0.95
        _EdgeDarken ("边缘变暗", Range(0,1)) = 0.4
        _EdgePower ("边缘曲线", Range(0.3,6)) = 1

        _Smoothness ("光滑度", Range(0,1)) = 0.62
        _Metallic ("金属度", Range(0,1)) = 0
        _SpecTint ("高光染色", Color) = (0.45,0.45,0.5,1)
        _Reflectivity ("基础反射率 F0", Range(0,0.2)) = 0.035
        _SpecIntensity ("高光强度", Range(0,3)) = 1
        _DiffuseIntensity ("漫反射强度", Range(0,2)) = 1
        _SpecBoost ("高光增益", Range(0,4)) = 0.75

        _SheenColor ("纱线丝光颜色", Color) = (0.5,0.51,0.58,1)
        _SheenStrength ("丝光强度", Range(0,2)) = 0.2
        _SheenPower ("丝光锐度", Range(0.5,8)) = 3.5

        _TearMaskTex ("破洞遮罩（白=完好）", 2D) = "white" {}
        _TearMaskOn ("启用破洞遮罩", Range(0,1)) = 0

        // 空白区域剔除（沿用 KKSP 的做法）
        _CutTexAlpha ("剔除：alpha 低于", Range(0,1)) = 0.02
        _CutTexLumaLow ("剔除：亮度低于", Range(0,1)) = 0
        _CutTexLumaHigh ("剔除：亮度高于（1=关）", Range(0,1)) = 1

        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.3
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1

        _AmbientColor ("环境光底色", Color) = (0.06,0.065,0.085,1)
        _AmbientBoost ("场景 SH 强度", Range(0,3)) = 0.5
        _Brightness ("暗部提亮", Range(0,3)) = 0
        _ShadowStrength ("阴影强度", Range(0,1)) = 1

        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 2
        _ZWriteMode ("写深度", Range(0,1)) = 1
    }

    SubShader
    {
        // Transparent-100：GrabPass 要先于普通透明物画，抓到的背景才是干净的
        Tags { "Queue"="Transparent-100" "RenderType"="Transparent" "IgnoreProjector"="True" }
        LOD 300

        GrabPass { "_DWPBRBackground" }

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            Cull [_CullMode]
            ZWrite [_ZWriteMode]
            ZTest LEqual
            Blend Off

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragStockings
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBRStockingsBody.cginc"
            ENDCG
        }
    }
    Fallback Off
}
