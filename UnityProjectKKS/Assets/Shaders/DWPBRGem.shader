// ============================================================================
// DWPBRGem · 宝石 / 水晶 / 钻石
// 色散折射（三通道不同 IOR）+ 内部刻面反射 + 吸收带色
// ============================================================================
Shader "DWPBRGem"
{
    Properties
    {
        _MainTex ("宝石贴图 RGB / A", 2D) = "white" {}
        _Color ("宝石染色", Color) = (1,1,1,1)
        _BumpMap ("刻面法线贴图", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _Alpha ("整体不透明度", Range(0,1)) = 1
        _RefractStrength ("折射强度", Range(0,3)) = 0.6
        _IOR ("折射率 IOR", Range(1,3)) = 1.75
        _Dispersion ("色散", Range(0,0.3)) = 0.03
        _Thickness ("厚度", Range(0,1)) = 0.2
        _AbsorptionColor ("吸收颜色（宝石主色）", Color) = (0.9,0.25,0.35,1)
        _AbsorptionDensity ("吸收密度", Range(0,20)) = 2.5
        _InnerColor ("内部反射颜色", Color) = (1,1,1,1)
        _Sparkle ("内部闪光", Range(0,4)) = 0.8

        _Smoothness ("光滑度", Range(0,1)) = 0.96
        _SpecTint ("高光染色", Color) = (1,1,1,1)
        _Reflectivity ("基础反射率 F0", Range(0,0.2)) = 0.08
        _SpecIntensity ("高光强度", Range(0,3)) = 1.5
        _SpecBoost ("高光增益", Range(0,4)) = 1

        _ReflectionTint ("反射染色", Color) = (1,1,1,1)
        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.5
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1
        _MatCap ("MatCap 假反射", 2D) = "black" {}
        _MatCapStrength ("MatCap 强度", Range(0,2)) = 0

        _ShadowStrength ("阴影强度", Range(0,1)) = 1
        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 0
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
            ZWrite Off
            ZTest LEqual
            Blend Off

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragGem
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBRGemBody.cginc"
            ENDCG
        }
    }
    Fallback Off
}
